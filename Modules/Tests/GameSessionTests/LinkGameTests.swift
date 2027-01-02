import ChessCore
import Foundation
import Testing
@testable import GameSession

@Suite struct LinkGameTests {
    /// `#expect` can't take a call that changes its value.
    private func check(_ passed: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(passed, sourceLocation: sourceLocation)
    }

    private func new(_ clock: String? = "600+2", host: Side = .white) -> LinkGame {
        LinkGame.new(id: "ab", begun: "2027-01-05T19:42:10+02:00", hostSide: host, clock: clock, start: nil)!
    }

    @Test func theRecordSaysWhoPlaysAndKeepsUnknownKeys() throws {
        var object = try #require(LinkGame.object(new(host: .black).record))
        object["later"] = ["kept": true]
        object["notes"] = ["you": ["w", [0, ""]]]
        let game = try #require(LinkGame(record: LinkGame.data(object)!))
        #expect(game.hostSide == .black && game.clocks == Clocks(white: 600_000, black: 600_000))
        let whole = try #require(LinkGame.object(game.record)), sent = try #require(LinkGame.object(game.official))
        #expect((whole["later"] as? [String: Bool]) == ["kept": true] && whole["notes"] != nil)
        #expect(sent["later"] != nil && sent["notes"] == nil && sent["review"] == nil)
    }

    @Test func eventsFollowTheRulesAndAnEndByRuleComesWithItsMove() throws {
        var game = new()
        for (move, left) in [("f2f3", 600_000), ("e7e5", 599_000), ("g2g4", 598_000)] {
            check(game.add(.move(Move(uci: move)!), left: left))
        }
        check(!game.add(.move(Move(uci: "e2e4")!), left: 1)) // not black's
        check(!game.add(.end(Outcome(.black, .checkmate)), left: nil)) // the board decides that
        check(!game.add(.takeback(1), left: nil))
        check(game.add(.move(Move(uci: "d8h4")!), left: 590_000))
        #expect(game.logText == "f2f3 e7e5 g2g4 d8h4 0-1:checkmate")
        #expect(game.left == [600_000, 599_000, 598_000, 590_000, nil])
        #expect(game.clocks == Clocks(white: 598_000, black: 590_000))
        #expect(LinkGame(record: game.record) == game)
    }

    @Test func resignationTimeAndAgreement() {
        var game = new()
        check(game.add(.move(Move(uci: "e2e4")!), left: 600_000))
        var resigned = game
        check(resigned.add(.end(Outcome(.black, .resignation)), left: 500_000))
        #expect(resigned.clocks.white == 500_000 && resigned.logText.hasSuffix("0-1:resignation"))
        var flagged = game
        check(flagged.add(.end(Outcome(.white, .time)), left: 0))
        #expect(flagged.clocks.black == 0)
        #expect(LinkGame(record: flagged.record) == flagged)
        var drawn = game
        check(drawn.add(.end(Outcome(.draw, .agreement)), left: 400_000))
        #expect(drawn.clocks.white == 400_000) // the Mac's, which records it
        check(!drawn.add(.move(Move(uci: "e7e5")!), left: 1))
    }

    @Test func shortenedForTheiPhonesOwnEvents() {
        var game = new()
        for move in ["e2e4", "e7e5", "g1f3"] { check(game.add(.move(Move(uci: move)!), left: 1_000)) }
        game.truncate(to: 2)
        #expect(game.logText == "e2e4 e7e5" && game.turn == .white && game.left.count == 2)
    }

    @Test(arguments: [
        #""log":"e2e5","left":[1]"#, #""log":"e2e4","left":[]"#, #""log":"e2e4 <1","left":[1,null]"#, #""log":"1-0:checkmate","left":[null]"#,
    ]) func aRecordThatBreaksTheRulesIsRefused(keys: String) throws {
        var object = try #require(LinkGame.object(new().record))
        object.merge(try #require(LinkGame.object(Data("{\(keys)}".utf8)))) { $1 }
        #expect(LinkGame(record: LinkGame.data(object)!) == nil)
    }

    @Test func otherKindsAndHugeCountersAreRefused() throws {
        var object = try #require(LinkGame.object(new().record))
        object["kind"] = "computer"
        #expect(LinkGame(record: LinkGame.data(object)!) == nil)
        #expect(LinkGame.new(id: "a", begun: "", hostSide: .white, clock: nil, start: "4k3/8/8/8/8/8/8/4K3 w - - 0 999999999999") == nil)
        #expect(LinkGame.new(id: "a", begun: "", hostSide: .white, clock: "nonsense", start: nil) == nil)
    }
}
