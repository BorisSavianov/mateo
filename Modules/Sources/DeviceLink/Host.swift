import Foundation
import Network

public enum LinkService {
    /// The name of the service on the local network. The Mac announces it under a neutral name.
    public static let type = "_mateolink._tcp"
}

/// The side that is called, the iPhone: announces itself and accepts devices whose key it trusts. Without a
/// network an iPhone's call to a Mac never got its answer over the direct radio, so the Mac does the calling.
public final class LinkHost: @unchecked Sendable {
    /// Connections whose other end has proved a trusted key.
    public let connections: AsyncStream<LinkConnection>

    private let feed: AsyncStream<LinkConnection>.Continuation
    private let queue = DispatchQueue(label: "link-host", qos: .userInitiated)
    private let parameters: NWParameters
    private let trusted: @Sendable () -> Set<Data>
    private let serviceName: String?
    private let timing: LinkTiming
    private var listener: NWListener?
    /// Told when you haven't allowed this app to use the local network.
    public var whenRefused: (@Sendable () -> Void)?

    public init(identity: LinkIdentity, trusted: @escaping @Sendable () -> Set<Data>,
                pairing: @escaping @Sendable () -> Bool = { false }, serviceName: String?, timing: LinkTiming = LinkTiming()) {
        parameters = LinkSecurity.parameters(identity: identity, trusted: trusted, pairing: pairing, queue: queue)
        self.trusted = trusted
        self.serviceName = serviceName
        self.timing = timing
        (connections, feed) = AsyncStream.makeStream()
    }

    /// Starts listening and answers with the port.
    @discardableResult
    public func start() async throws -> NWEndpoint.Port {
        let listener = try NWListener(using: parameters)
        if let serviceName { listener.service = NWListener.Service(name: serviceName, type: LinkService.type) }
        listener.newConnectionHandler = { [weak self] incoming in
            guard let self else { return }
            let connection = LinkConnection(incoming, queue: DispatchQueue(label: "link", qos: .userInitiated), timing: timing,
                                            trusted: trusted)
            // Handed on only once it has spoken, which it can't without a trusted key.
            connection.whenHeard = { [weak self, weak connection] in
                if let connection { self?.feed.yield(connection) }
            }
            connection.start()
        }
        self.listener = listener
        return try await withCheckedThrowingContinuation { done in
            nonisolated(unsafe) var answered = false // only touched on `queue`
            listener.stateUpdateHandler = { [whenRefused] state in
                if state.isRefusal { whenRefused?() }
                switch state {
                case .ready where !answered:
                    answered = true
                    done.resume(returning: listener.port ?? .any)
                case .failed(let error) where !answered:
                    answered = true
                    done.resume(throwing: error)
                default: break
                }
            }
            listener.start(queue: queue)
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        feed.finish()
    }
}

/// The side that calls, the Mac: looks for the iPhone.
public final class LinkBrowser: @unchecked Sendable {
    public struct Found: Sendable {
        public let name: String
        public let endpoint: NWEndpoint
        /// Where it was seen, such as en0 or awdl0.
        public let interfaces: [String]
    }

    public let found: AsyncStream<[Found]>
    private let feed: AsyncStream<[Found]>.Continuation
    private let queue = DispatchQueue(label: "link-browser", qos: .userInitiated)
    private let browser: NWBrowser
    /// Told when you haven't allowed this app to use the local network.
    public var whenRefused: (@Sendable () -> Void)?

    public init() {
        let parameters = NWParameters.tcp
        parameters.includePeerToPeer = true
        browser = NWBrowser(for: .bonjour(type: LinkService.type, domain: nil), using: parameters)
        (found, feed) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    /// Which of the iPhones seen to call. Your own, when its key is known. Otherwise each in turn, so that a
    /// stranger's iPhone nearby can't stand in front of yours while you pair them.
    public static func pick(_ names: [String], peers: [String], tried: inout Set<String>) -> String? {
        if let own = names.first(where: { name in peers.contains { name.hasSuffix($0) } }) { return own }
        if names.allSatisfy(tried.contains) { tried = [] }
        let next = names.first { !tried.contains($0) }
        if let next { tried.insert(next) }
        return next
    }

    public func start() {
        browser.browseResultsChangedHandler = { [feed] results, _ in
            feed.yield(results.compactMap { result in
                guard case let .service(name, _, _, _) = result.endpoint else { return nil }
                return Found(name: name, endpoint: result.endpoint, interfaces: result.interfaces.map(\.name))
            })
        }
        browser.stateUpdateHandler = { [whenRefused] state in
            switch state {
            case .waiting(let error), .failed(let error): if error.isRefusal { whenRefused?() }
            default: break
            }
        }
        browser.start(queue: queue)
    }

    public func stop() {
        browser.cancel()
        feed.finish()
    }
}

private extension NWListener.State {
    var isRefusal: Bool {
        switch self {
        case .waiting(let error), .failed(let error): error.isRefusal
        default: false
        }
    }
}

extension NWError {
    /// The answer of the local network service when Settings says no (kDNSServiceErr_PolicyDenied).
    var isRefusal: Bool { if case .dns(-65570) = self { true } else { false } }
}
