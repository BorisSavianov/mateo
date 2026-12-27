import Foundation
import Network

public struct LinkTiming: Sendable {
    public var ping: Duration
    public var silence: Duration
    /// How long an attempt may take. The direct radio path is slower to set up than a lost connection
    /// may stay unnoticed.
    public var connect: Duration

    public init(ping: Duration = .seconds(2), silence: Duration = .seconds(6), connect: Duration = .seconds(20)) {
        self.ping = ping
        self.silence = silence
        self.connect = connect
    }
}

public enum LinkEvent: Sendable, Equatable {
    /// The other device has been heard: its key is the trusted one, and it trusts ours.
    case connected
    case message(Data)
    /// The last event, with the reason in words for the log.
    case closed(String)
}

/// TLS 1.3 in which each side proves it holds a key the other already trusts. While `pairing` says so, a key
/// not yet known gets through too, for a connection that carries nothing but `pair`.
enum LinkSecurity {
    static func key(of certificate: SecCertificate) -> Data? {
        SecCertificateCopyKey(certificate).flatMap { SecKeyCopyExternalRepresentation($0, nil) as Data? }
    }

    static func parameters(identity: LinkIdentity, trusted: @escaping @Sendable () -> Set<Data>,
                           pairing: @escaping @Sendable () -> Bool, queue: DispatchQueue) -> NWParameters {
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv13)
        if let own = sec_identity_create(identity.secIdentity) { sec_protocol_options_set_local_identity(options, own) }
        sec_protocol_options_set_peer_authentication_required(options, true)
        sec_protocol_options_set_verify_block(options, { _, trust, complete in
            let chain = SecTrustCopyCertificateChain(sec_trust_copy_ref(trust).takeRetainedValue()) as? [SecCertificate]
            let key = chain?.first.flatMap(Self.key)
            complete(key.map { trusted().contains($0) || pairing() } ?? false)
        }, queue)
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: tls, tcp: tcp)
        parameters.includePeerToPeer = true
        return parameters
    }
}

/// One encrypted connection to the other device. Each side sends a sign of life, and silence ends it.
public final class LinkConnection: @unchecked Sendable {
    public let events: AsyncStream<LinkEvent>

    static let sign = Data(#"{"k":"ping"}"#.utf8)

    // Everything below is only touched on `queue`.
    private let connection: NWConnection
    private let queue: DispatchQueue
    private let timing: LinkTiming
    private let feed: AsyncStream<LinkEvent>.Continuation
    private var reader = Frames.Reader()
    private var lastHeard = ContinuousClock.now
    private var timer: (any DispatchSourceTimer)?
    private var ready = false
    private var heard = false
    private var muted = false
    private var closed = false
    private let trusted: @Sendable () -> Set<Data>
    private var peer: Data?
    private var isKnown = false
    var whenHeard: (@Sendable () -> Void)?

    init(_ connection: NWConnection, queue: DispatchQueue, timing: LinkTiming, trusted: @escaping @Sendable () -> Set<Data>) {
        self.connection = connection
        self.queue = queue
        self.timing = timing
        self.trusted = trusted
        (events, feed) = AsyncStream.makeStream()
    }

    /// Calls the other device.
    public convenience init(to endpoint: NWEndpoint, identity: LinkIdentity, trusted: @escaping @Sendable () -> Set<Data>,
                            pairing: @escaping @Sendable () -> Bool = { false }, timing: LinkTiming = LinkTiming()) {
        let queue = DispatchQueue(label: "link", qos: .userInitiated)
        let parameters = LinkSecurity.parameters(identity: identity, trusted: trusted, pairing: pairing, queue: queue)
        self.init(NWConnection(to: endpoint, using: parameters), queue: queue, timing: timing, trusted: trusted)
        start()
    }

    /// The key the other device proved it holds, once connected: 65 bytes.
    public var peerKey: Data? { queue.sync { peer } }
    /// False for a connection that got through only because pairing was open.
    public var isTrusted: Bool { queue.sync { isKnown } }

    func start() {
        queue.async { [self] in
            lastHeard = .now
            connection.stateUpdateHandler = { [weak self] state in self?.changed(to: state) }
            connection.start(queue: queue)
            let timer = DispatchSource.makeTimerSource(queue: queue)
            let every = timing.ping.seconds
            timer.schedule(deadline: .now() + every, repeating: every)
            timer.setEventHandler { [self] in tick() } // holds the connection until it closes
            timer.resume()
            self.timer = timer
        }
    }

    public func send(_ message: Data) throws {
        let frame = try Frames.frame(message)
        queue.async { [self] in write(frame) }
    }

    public func close() {
        queue.async { [self] in end("closed here") }
    }

    /// Which of the device's network interfaces carry the connection, such as en0 (Wi-Fi) or awdl0
    /// (directly between Apple devices). No addresses.
    public func interfaces() async -> String {
        await withCheckedContinuation { done in
            queue.async { [self] in
                guard let path = connection.currentPath else { return done.resume(returning: "none") }
                var used = ""
                if case let .hostPort(host, _)? = path.remoteEndpoint, let interface = "\(host)".split(separator: "%").dropFirst().first {
                    used = "to the peer over \(interface), "
                }
                done.resume(returning: used + "path " + path.availableInterfaces.map { "\($0.name) \($0.type)" }.joined(separator: " and "))
            }
        }
    }

    /// For tests: stay open and say nothing, as a locked phone does.
    func mute() {
        queue.sync { muted = true }
    }

    private func changed(to state: NWConnection.State) {
        switch state {
        case .ready:
            identify()
            ready = true
            lastHeard = .now // silence counts from here
            write(try? Frames.frame(Self.sign))
            receive()
        case .failed(let error): end("failed: \(error)")
        case .cancelled: end("cancelled")
        default: break // waiting and preparing: the silence limit decides how long
        }
    }

    private func identify() {
        guard let tls = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata else { return }
        var first: SecCertificate?
        _ = sec_protocol_metadata_access_peer_certificate_chain(tls.securityProtocolMetadata) { certificate in
            if first == nil { first = sec_certificate_copy_ref(certificate).takeRetainedValue() }
        }
        peer = first.flatMap(LinkSecurity.key)
        isKnown = peer.map { trusted().contains($0) } ?? false
    }

    private static func isPairing(_ message: Data) -> Bool {
        ((try? JSONSerialization.jsonObject(with: message)) as? [String: Any])?["k"] as? String == "pair"
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, finished, error in
            guard let self, !closed else { return }
            if let data, !data.isEmpty {
                do {
                    for message in try reader.read(data) { take(message) }
                } catch {
                    return end("too large a message")
                }
            }
            if let error { return end("failed: \(error)") }
            if finished { return end("closed by the other device") }
            receive()
        }
    }

    private func take(_ message: Data) {
        lastHeard = .now
        if !heard {
            heard = true
            feed.yield(.connected)
            whenHeard?()
            whenHeard = nil
        }
        guard message != Self.sign else { return }
        guard isKnown || Self.isPairing(message) else { return end("not paired") }
        feed.yield(.message(message))
    }

    private func write(_ frame: Data?) {
        guard let frame, !closed, !muted else { return }
        connection.send(content: frame, completion: .contentProcessed { _ in })
    }

    private func tick() {
        // An attempt that never got through says where it stood, such as waiting for a network.
        let limit = ready ? timing.silence : timing.connect
        if ContinuousClock.now - lastHeard > limit { return end(ready ? "silent" : "no answer, \(connection.state)") }
        if ready { write(try? Frames.frame(Self.sign)) }
    }

    private func end(_ reason: String) {
        guard !closed else { return }
        closed = true
        timer?.cancel()
        timer = nil
        whenHeard = nil
        connection.stateUpdateHandler = nil
        connection.cancel()
        feed.yield(.closed(reason))
        feed.finish()
    }
}

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
