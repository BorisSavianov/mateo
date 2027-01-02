import ChessCore
import Foundation
@testable import GameSession
import Testing

/// A game with a friend: the link's rules, and a record of its own kind.
@Suite struct FriendGameTests {
    static func object(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    static func you(_ data: Data) throws -> String? {
        ((try object(data)["notes"] as? [String: Any])?["you"] as? [Any])?.first as? String
    }

    static func playing(host side: Side = .white) -> LinkPair {
        var pair = LinkPair(play: .friend)
        pair.connect()
        pair.act(.host, .invite(side: side, control: TimeControl("600+2"), start: nil))
        pair.act(.guest, .accept)
        return pair
    }

    @Test func eachSideKeepsItsOwnRecordOfTheSameGame() throws {
        var pair = Self.playing(host: .black)
        pair.play("e2e4")
        pair.play("e7e5")
        #expect(pair.agrees)
        let id = try #require(pair.host.current?.id)
        for (role, side) in [(LinkRole.host, "b"), (.guest, "w")] {
            let record = try #require(pair.saved[role]![id])
            let all = try Self.object(record)
            #expect(all["kind"] as? String == "friend" && all["v"] as? Int == 2)
            #expect(all["white"] as? [String: String] == ["friend": "guest"] && all["black"] as? [String: String] == ["friend": "host"])
            #expect(try Self.you(record) == side, "\(role)")
        }
    }

    @Test func notesNeverCrossToTheFriend() throws {
        var pair = Self.playing()
        pair.play("e2e4")
        pair.disconnect()
        pair.connect()
        pair.play("e7e5")
        for (_, message) in pair.sent {
            if let record = message.record { #expect(try Self.object(record)["notes"] == nil) }
        }
        #expect(pair.agrees)
    }

    /// The host's app started afresh and got the game back from the guest.
    @Test func aGameComingBackFromTheGuestIsMarkedAsTheHostsOwn() throws {
        var pair = Self.playing()
        pair.play("e2e4")
        let id = try #require(pair.host.current?.id)
        pair.host = LinkMachine(role: .host, device: "macdevic", play: .friend, seed: 9, begun: { "2027-01-05" })
        pair.saved[.host] = [:]
        pair.connect()
        #expect(try Self.you(#require(pair.saved[.host]![id])) == "w")
    }

    @Test func gamesBetweenYourDevicesStayOutOfIt() throws {
        var between = LinkPair.playing()
        between.play("e2e4")
        let record = try #require(between.saved[.host]!.values.first)
        let game = try #require(LinkGame(record: record))
        #expect(game.play == .devices)
        let friend = LinkMachine(role: .host, device: "x", play: .friend, games: [game], seed: 1, begun: { "2027-01-05" })
        #expect(friend.current == nil && friend.games.isEmpty)
    }

    /// Only what the host sends gets lost for a while: the guest resigns on an old board, and the next game has
    /// begun before it hears anything. Its record of the first one must still end up like the host's.
    @Test func aGameTheGuestLeftBehindIsPutRight() throws {
        var pair = Self.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        pair.act(.host, .move(Move(uci: "g1f3")!), deliver: false)
        pair.wire = []
        pair.act(.guest, .resign, deliver: false)
        pair.deliver(to: .host)
        pair.wire = []
        let first = try #require(pair.host.current?.id)
        pair.act(.guest, .invite(side: .white, control: nil, start: nil), deliver: false)
        pair.deliver(to: .host)
        pair.wire = []
        pair.act(.host, .accept, deliver: false)
        pair.wire = []
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.host.current?.id != first)
        let mine = pair.saved[.host]![first].flatMap { LinkGame(record: $0) }
        let kept = try #require(pair.saved[.guest]![first])
        #expect(LinkGame(record: kept)?.logText == mine?.logText)
        #expect(try Self.you(kept) == "b")
    }
}
