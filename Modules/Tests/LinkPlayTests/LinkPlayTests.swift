import ChessCore
import DeviceLink
import Foundation
import GameSession
import Network
import Testing

/// The game over the real connection, on this Mac's loopback: what the app does with `LinkedSession` and
/// `LinkConnection`, without the app.
@MainActor private final class Channel: LinkChannel {
    let connection: LinkConnection
    init(_ connection: LinkConnection) { self.connection = connection }
    func send(_ message: Data) { try? connection.send(message) }
    func close() { connection.close() }

    func feed(_ session: LinkedSession) -> Task<Void, Never> {
        Task {
            for await event in connection.events {
                switch event {
                case .connected: session.opened(self)
                case .message(let data): session.received(data, from: self)
                case .closed: session.closed(self)
                }
            }
        }
    }
}

private actor Store: LinkStore {
    var records: [String: Data] = [:]
    var memory = LinkMemory()
    func save(_ record: Data) async throws {
        let id = (try JSONSerialization.jsonObject(with: record) as? [String: Any])?["id"] as? String
        records[id ?? ""] = record
    }
    func discard(_ id: String) async throws { records[id] = nil }
    func remember(_ memory: LinkMemory) async throws { self.memory = memory }
}

@MainActor private func wait(_ what: String, until done: () -> Bool) async throws {
    let began = ContinuousClock.now
    while !done() {
        if ContinuousClock.now - began > .seconds(10) {
            Issue.record("never: \(what)")
            throw CancellationError()
        }
        try await Task.sleep(for: .milliseconds(20))
    }
}

@MainActor @Suite(.serialized) struct LinkPlayTests {
    private func connect(_ mac: LinkedSession, _ phone: LinkedSession, host: LinkIdentity, caller: LinkIdentity)
        async throws -> (LinkHost, Channel, Channel, [Task<Void, Never>]) {
        // The iPhone announces itself and is called (D-055).
        let listener = LinkHost(identity: host, trusted: { [key = caller.publicKey] in [key] }, serviceName: nil)
        let port = try await listener.start()
        let call = Channel(LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: caller,
                                          trusted: { [key = host.publicKey] in [key] }))
        var incoming = listener.connections.makeAsyncIterator()
        let macFeed = call.feed(mac)
        let answered = Channel(try #require(await incoming.next()))
        return (listener, call, answered, [macFeed, answered.feed(phone)])
    }

    @Test func aGameOverTheRealConnectionAndOverTheNextOne() async throws {
        let (macKey, phoneKey) = (try LinkIdentity(), try LinkIdentity())
        let mac = LinkedSession(role: .mac, device: "macdevic", store: Store())
        let phone = LinkedSession(role: .iphone, device: "phonedev", store: Store())
        var (listener, call, answered, feeds) = try await connect(mac, phone, host: phoneKey, caller: macKey)
        try await wait("connected") { mac.isConnected && phone.isConnected }
        phone.invite(side: .white, control: TimeControl("600+2"), start: nil)
        try await wait("invited") { mac.invitation != nil }
        mac.accept()
        try await wait("open") { mac.isLive && phone.isLive }
        for (session, move) in [(phone, "e2e4"), (mac, "e7e5"), (phone, "g1f3")] {
            try await wait("turn for \(move)") { session.isYourTurn }
            try session.play(Move(uci: move)!)
        }
        try await wait("three moves") { mac.state?.logText == "e2e4 e7e5 g1f3" && phone.state?.logText == mac.state?.logText }
        call.close()
        try await wait("closed") { !mac.isConnected && !phone.isConnected }
        listener.stop()
        feeds.forEach { $0.cancel() }
        (listener, call, answered, feeds) = try await connect(mac, phone, host: phoneKey, caller: macKey)
        try await wait("open again") { mac.isLive && phone.isLive && mac.isYourTurn }
        #expect(mac.state?.logText == "e2e4 e7e5 g1f3" && phone.state?.logText == "e2e4 e7e5 g1f3")
        #expect(mac.gameID == phone.gameID)
        call.close()
        answered.close()
        listener.stop()
        feeds.forEach { $0.cancel() }
    }

    @Test func aWrongKeyIsNeverHandedToTheGame() async throws {
        let (macKey, phoneKey, strangerKey) = (try LinkIdentity(), try LinkIdentity(), try LinkIdentity())
        let listener = LinkHost(identity: phoneKey, trusted: { [key = macKey.publicKey] in [key] }, serviceName: nil)
        let port = try await listener.start()
        let call = LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: strangerKey,
                                  trusted: { [key = phoneKey.publicKey] in [key] })
        var closed = false
        for await event in call.events {
            #expect(event != .connected)
            if case .closed = event { closed = true }
        }
        #expect(closed)
        listener.stop()
        var incoming = listener.connections.makeAsyncIterator()
        #expect(await incoming.next() == nil)
    }

    /// The keys haven't arrived: in the two minutes of pairing the connection is made and carries only `pair`,
    /// both show the same six digits, and both learn the key the other really used.
    @Test func pairingWithACodeOverTheRealConnection() async throws {
        let (macKey, phoneKey) = (try LinkIdentity(), try LinkIdentity())
        let listener = LinkHost(identity: phoneKey, trusted: { [] }, pairing: { true }, serviceName: nil)
        let port = try await listener.start()
        let call = LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: macKey, trusted: { [] }, pairing: { true })
        let fromMac = call.events
        var atMac = fromMac.makeAsyncIterator()
        #expect(await atMac.next() == .connected)
        var incoming = listener.connections.makeAsyncIterator()
        let server = try #require(await incoming.next())
        var atPhone = server.events.makeAsyncIterator()
        #expect(await atPhone.next() == .connected)
        #expect(!call.isTrusted && !server.isTrusted)
        var mac = Pairing(role: .mac, own: macKey.publicKey, peer: try #require(call.peerKey))
        var phone = Pairing(role: .iphone, own: phoneKey.publicKey, peer: try #require(server.peerKey))
        func send(_ effects: [PairingEffect], _ connection: LinkConnection) throws {
            for case .send(let data) in effects { try connection.send(data) }
        }
        _ = mac.start(at: .zero)
        try send(phone.start(at: .zero), server)
        guard case .message(let one)? = await atMac.next() else { return }
        try send(mac.receive(one, at: .zero), call)
        guard case .message(let two)? = await atPhone.next() else { return }
        try send(phone.receive(two, at: .zero), server)
        guard case .message(let three)? = await atMac.next() else { return }
        _ = mac.receive(three, at: .zero)
        #expect(mac.code != nil && mac.code == phone.code)
        try send(phone.confirm(at: .zero), server)
        guard case .message(let yes)? = await atMac.next() else { return }
        _ = mac.receive(yes, at: .zero)
        let trusted = mac.confirm(at: .zero)
        try send(trusted, call)
        #expect(trusted.contains(.trust(phoneKey.publicKey)))
        guard case .message(let back)? = await atPhone.next() else { return }
        #expect(phone.receive(back, at: .zero) == [.trust(macKey.publicKey)])
        call.close()
        listener.stop()
    }

    @Test func nothingButPairingGetsThroughAnUnknownKey() async throws {
        let (macKey, phoneKey) = (try LinkIdentity(), try LinkIdentity())
        let listener = LinkHost(identity: phoneKey, trusted: { [] }, pairing: { true }, serviceName: nil)
        let port = try await listener.start()
        let call = LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: macKey, trusted: { [] }, pairing: { true })
        var atMac = call.events.makeAsyncIterator()
        #expect(await atMac.next() == .connected)
        var incoming = listener.connections.makeAsyncIterator()
        let server = try #require(await incoming.next())
        try call.send(Data(#"{"k":"hello","link":1,"lowest":1,"device":"x"}"#.utf8))
        var seen: [LinkEvent] = []
        for await event in server.events { seen.append(event) }
        #expect(seen == [.connected, .closed("not paired")])
        call.close()
        listener.stop()
    }
}
