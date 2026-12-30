import Foundation
import Network
import Testing
@testable import DeviceLink

/// Real TLS over this Mac's loopback: what gets through, what is refused, and what silence does.
@Suite(.serialized) struct LinkTests {
    private static let quick = LinkTiming(ping: .milliseconds(100), silence: .milliseconds(600), connect: .seconds(2))

    /// The first `count` events of a connection, or as many as arrive within ten seconds.
    private func events(_ connection: LinkConnection, until done: @escaping @Sendable ([LinkEvent]) -> Bool) async -> [LinkEvent] {
        let reading = Task {
            var seen: [LinkEvent] = []
            for await event in connection.events {
                seen.append(event)
                if done(seen) { break }
            }
            return seen
        }
        let limit = Task {
            try? await Task.sleep(for: .seconds(10))
            reading.cancel()
        }
        defer { limit.cancel() }
        return await reading.value
    }

    private func pair(hostTrusts: Set<Data>, clientTrusts: Set<Data>, host: LinkIdentity, client: LinkIdentity) async throws -> (LinkHost, LinkConnection) {
        let listener = LinkHost(identity: host, trusted: { hostTrusts }, serviceName: nil, timing: Self.quick)
        let port = try await listener.start()
        let connection = LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: client,
                                        trusted: { clientTrusts }, timing: Self.quick)
        return (listener, connection)
    }

    @Test func twoTrustedDevicesExchangeMessages() async throws {
        let (mac, phone) = (try LinkIdentity(), try LinkIdentity())
        let (listener, client) = try await pair(hostTrusts: [phone.publicKey], clientTrusts: [mac.publicKey], host: mac, client: phone)
        var incoming = listener.connections.makeAsyncIterator()
        let server = try #require(await incoming.next())
        let atPhone = await events(client) { $0.contains(.connected) }
        #expect(atPhone == [.connected])
        try client.send(Data("e2e4".utf8))
        let atMac = await events(server) { $0.contains(.message(Data("e2e4".utf8))) }
        #expect(atMac.contains(.connected) && atMac.contains(.message(Data("e2e4".utf8))))
        try server.send(Data("e7e5".utf8))
        let reply = await events(client) { !$0.isEmpty }
        #expect(reply == [.message(Data("e7e5".utf8))])
        client.close()
        listener.stop()
    }

    @Test func theMacRefusesAnUnknownKey() async throws {
        let (mac, phone, stranger) = (try LinkIdentity(), try LinkIdentity(), try LinkIdentity())
        let (listener, client) = try await pair(hostTrusts: [phone.publicKey], clientTrusts: [mac.publicKey], host: mac, client: stranger)
        try? client.send(Data("e2e4".utf8))
        let seen = await events(client) { $0.contains { if case .closed = $0 { true } else { false } } }
        #expect(!seen.contains(.connected))
        #expect(seen.last.map { if case .closed = $0 { true } else { false } } == true)
        listener.stop()
        // Nothing was handed to the app.
        var incoming = listener.connections.makeAsyncIterator()
        #expect(await incoming.next() == nil)
    }

    @Test func theiPhoneRefusesAnUnknownKey() async throws {
        let (mac, phone, stranger) = (try LinkIdentity(), try LinkIdentity(), try LinkIdentity())
        let (listener, client) = try await pair(hostTrusts: [phone.publicKey], clientTrusts: [mac.publicKey], host: stranger, client: phone)
        let seen = await events(client) { $0.contains { if case .closed = $0 { true } else { false } } }
        #expect(!seen.contains(.connected))
        listener.stop()
        var incoming = listener.connections.makeAsyncIterator()
        #expect(await incoming.next() == nil)
    }

    @Test func silenceEndsTheConnection() async throws {
        let (mac, phone) = (try LinkIdentity(), try LinkIdentity())
        let (listener, client) = try await pair(hostTrusts: [phone.publicKey], clientTrusts: [mac.publicKey], host: mac, client: phone)
        var incoming = listener.connections.makeAsyncIterator()
        let server = try #require(await incoming.next())
        _ = await events(client) { $0.contains(.connected) }
        server.mute() // still open, but says nothing, as a sleeping phone does
        let began = ContinuousClock.now
        let seen = await events(client) { $0.contains(.closed("silent")) }
        #expect(seen == [.closed("silent")])
        #expect(ContinuousClock.now - began < .seconds(3))
        listener.stop()
    }

    /// Setting up the direct radio path can take longer than a lost connection may go unnoticed, so an
    /// attempt has a limit of its own.
    @Test func anAttemptIsGivenLongerThanSilence() async throws {
        let slow = LinkTiming(ping: .milliseconds(100), silence: .milliseconds(300), connect: .milliseconds(1500))
        let deaf = try NWListener(using: .tcp) // takes the call and never says a word
        nonisolated(unsafe) var held: [NWConnection] = []
        deaf.newConnectionHandler = { held.append($0); $0.start(queue: .global()) }
        let port = try await withCheckedThrowingContinuation { done in
            deaf.stateUpdateHandler = { if case .ready = $0 { done.resume(returning: deaf.port ?? .any) } }
            deaf.start(queue: .global())
        }
        let phone = try LinkIdentity()
        let began = ContinuousClock.now
        let client = LinkConnection(to: .hostPort(host: "127.0.0.1", port: port), identity: phone, trusted: { [] }, timing: slow)
        let seen = await events(client) { $0.contains { if case .closed = $0 { true } else { false } } }
        #expect(seen.count == 1)
        #expect(ContinuousClock.now - began > .milliseconds(1400))
        deaf.cancel()
    }

    @Test func nobodyThereEndsTheAttempt() async throws {
        let phone = try LinkIdentity()
        let client = LinkConnection(to: .hostPort(host: "127.0.0.1", port: 9), identity: phone, trusted: { [] }, timing: Self.quick)
        let seen = await events(client) { $0.contains { if case .closed = $0 { true } else { false } } }
        #expect(seen.count == 1)
    }
}

@Suite struct CallChoiceTests {
    @Test func yourOwnPhoneIsCalledWhenItsKeyIsKnown() {
        var tried: Set<String> = []
        for _ in 1...3 {
            #expect(LinkBrowser.pick(["chess-theirs", "chess-mine"], peers: ["mine"], tried: &tried) == "chess-mine")
        }
    }

    @Test func otherwiseEachPhoneHasItsTurnSoThatAStrangersCannotStandInFront() {
        var tried: Set<String> = []
        let seen = ["chess-theirs", "chess-mine"]
        let calls = (1...4).map { _ in LinkBrowser.pick(seen, peers: [], tried: &tried) }
        #expect(calls == ["chess-theirs", "chess-mine", "chess-theirs", "chess-mine"])
    }

    @Test func noPhoneNoCall() {
        var tried: Set<String> = []
        #expect(LinkBrowser.pick([], peers: ["mine"], tried: &tried) == nil)
    }
}
