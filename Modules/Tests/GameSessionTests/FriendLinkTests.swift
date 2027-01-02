import Foundation
@testable import GameSession
import Testing

/// The connection to a friend over a group session: numbered, sorted, and for two people only.
@Suite struct FriendLinkTests {
    static let ada = UUID(), bo = UUID(), cy = UUID()

    static func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }
    static func message(_ text: String) -> Data { Data(#"{"say":"\#(text)"}"#.utf8) }

    /// The envelopes among these effects.
    static func sent(_ effects: [FriendLink.Effect]) -> [(data: Data, to: UUID?)] {
        effects.compactMap { if case .send(let data, let to) = $0 { (data, to) } else { nil } }
    }

    static func delivered(_ effects: [FriendLink.Effect]) -> [String] {
        effects.compactMap { if case .message(let data) = $0 { text(data) } else { nil } }
    }

    /// A host and a guest who have heard each other once.
    static func pair() -> (host: FriendLink, guest: FriendLink) {
        var host = FriendLink(isHost: true, instance: 1), guest = FriendLink(isHost: false, instance: 2)
        _ = guest.connect()
        let hello = sent(guest.send(message("hello"), on: guest.connection))[0]
        _ = host.receive(hello.data, from: bo)
        let answer = sent(host.send(message("hello too"), on: host.connection))[0]
        _ = guest.receive(answer.data, from: ada)
        return (host, guest)
    }

    static func envelopes(_ link: inout FriendLink, _ words: [String]) -> [Data] {
        words.flatMap { sent(link.send(message($0), on: link.connection)).map(\.data) }
    }

    @Test func theFirstMessageOpensTheConnectionOnBothSides() {
        var host = FriendLink(isHost: true, instance: 1), guest = FriendLink(isHost: false, instance: 2)
        #expect(guest.connect() == [.opened(1)])
        let hello = Self.sent(guest.send(Self.message("hello"), on: 1))
        #expect(hello.count == 1 && hello[0].to == nil)
        let effects = host.receive(hello[0].data, from: Self.bo)
        #expect(effects.first == .opened(1) && Self.delivered(effects) == [Self.text(Self.message("hello"))])
        #expect(host.other == Self.bo)
        #expect(Self.sent(host.send(Self.message("hello too"), on: 1)).map(\.to) == [Self.bo])
    }

    @Test func lateMessagesArePutBackInOrderAndRepeatedOnesDropped() {
        var (host, guest) = Self.pair()
        let sent = Self.envelopes(&guest, ["a", "b", "c"])
        #expect(Self.delivered(host.receive(sent[2], from: Self.bo)) == [])
        #expect(Self.delivered(host.receive(sent[1], from: Self.bo)) == [])
        #expect(Self.delivered(host.receive(sent[0], from: Self.bo)).count == 3)
        #expect(host.receive(sent[1], from: Self.bo).isEmpty && host.receive(sent[0], from: Self.bo).isEmpty)
    }

    /// A lost message holds back everything after it, so the game hears nothing and connects again.
    @Test func aNewConnectionLeavesTheOldOneBehind() {
        var (host, guest) = Self.pair()
        let old = Self.envelopes(&guest, ["lost", "held"])
        #expect(Self.delivered(host.receive(old[1], from: Self.bo)) == [])
        #expect(guest.connect() == [.opened(2)])
        let fresh = Self.envelopes(&guest, ["again"])
        let effects = host.receive(fresh[0], from: Self.bo)
        #expect(effects.first == .opened(2) && Self.delivered(effects).count == 1)
        #expect(host.receive(old[0], from: Self.bo).isEmpty)
        #expect(host.send(Self.message("stale"), on: 1).isEmpty)
    }

    @Test func aFriendWhoStartedAfreshGetsAHigherNumber() {
        var (host, _) = Self.pair()
        for _ in 0..<4 { _ = host.connect() }
        var again = FriendLink(isHost: false, instance: 3)
        _ = again.connect()
        let effects = host.receive(Self.envelopes(&again, ["hello"])[0], from: Self.bo)
        #expect(effects == [.opened(6)])
    }

    @Test func aThirdPersonIsToldTheGameIsFull() {
        var (host, _) = Self.pair()
        var third = FriendLink(isHost: false, instance: 3)
        _ = third.connect()
        let effects = host.receive(Self.envelopes(&third, ["hello"])[0], from: Self.cy)
        #expect(Self.sent(effects).map(\.to) == [Self.cy] && Self.delivered(effects).isEmpty && !effects.contains(.opened(1)))
        #expect(third.receive(Self.sent(effects)[0].data, from: Self.ada) == [.full])
        #expect(third.isFull && third.send(Self.message("more"), on: third.connection).isEmpty && third.connect().isEmpty)
    }

    @Test func whenTheOtherLeavesItsPlaceIsFreeButNotForOneTurnedAway() {
        var (host, _) = Self.pair()
        var third = FriendLink(isHost: false, instance: 3)
        _ = third.connect()
        _ = host.receive(Self.envelopes(&third, ["hello"])[0], from: Self.cy)
        #expect(host.present([Self.cy]) == [.gone] && host.other == nil)
        _ = third.connect()
        #expect(Self.delivered(host.receive(Self.envelopes(&third, ["may I"])[0], from: Self.cy)).isEmpty && host.other == nil)
        var back = FriendLink(isHost: false, instance: 4)
        _ = back.connect()
        #expect(Self.delivered(host.receive(Self.envelopes(&back, ["me again"])[0], from: UUID())).count == 1)
    }

    @Test func twoGuestsIgnoreEachOtherAndRubbishIsIgnored() {
        var one = FriendLink(isHost: false, instance: 1), other = FriendLink(isHost: false, instance: 2)
        _ = one.connect()
        #expect(other.receive(Self.envelopes(&one, ["hello"])[0], from: Self.ada).isEmpty && other.other == nil)
        #expect(other.receive(Data("rubbish".utf8), from: Self.ada).isEmpty)
        #expect(other.receive(Data(#"{"i":1,"h":true}"#.utf8), from: Self.ada).isEmpty)
    }
}
