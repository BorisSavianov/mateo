import ChessCore
import Foundation
import Testing
@testable import MateoTest

/// What the test screen does with a board that follows along on another device.
@Suite struct TrialLaneTests {
    private func game(_ id: String, _ moves: String = "") -> TrialGame {
        TrialGame(id: id, log: moves.split(separator: " ").map(String.init))
    }

    @Test func aMoveMadeHereLengthensTheGame() {
        var lane = TrialLane(plays: .white, game: game("a"))
        let r1 = lane.made(["e2e4"])
        #expect(r1)
        #expect(lane.game == game("a", "e2e4"))
        let r2 = lane.made(["e2e4"]) // nothing new to send
        #expect(!r2)
    }

    @Test func aLongerVersionFromTheOtherDeviceCounts() {
        var lane = TrialLane(plays: .white, game: game("a", "e2e4"))
        let r3 = lane.receive(game("a", "e2e4 e7e5"), theirsWins: false)
        #expect(r3)
        #expect(lane.game == game("a", "e2e4 e7e5"))
    }

    @Test func anOlderOrRepeatedVersionChangesNothing() {
        var lane = TrialLane(plays: .white, game: game("a", "e2e4 e7e5"))
        let r4 = lane.receive(game("a", "e2e4"), theirsWins: true)
        #expect(!r4)
        let r5 = lane.receive(game("a", "e2e4 e7e5"), theirsWins: true)
        #expect(!r5)
        #expect(lane.game == game("a", "e2e4 e7e5"))
    }

    @Test func whenBothMovedOneSideDecides() {
        var mac = TrialLane(plays: .white, game: game("a", "e2e4"))
        let r6 = mac.receive(game("a", "d2d4"), theirsWins: false)
        #expect(!r6)
        #expect(mac.game == game("a", "e2e4"))
        let r7 = mac.receive(game("a", "d2d4"), theirsWins: true)
        #expect(r7)
        #expect(mac.game == game("a", "d2d4"))
    }

    @Test func anotherGameIsTakenOnlyWhereTheirsWins() {
        var lane = TrialLane(plays: .black, game: game("a", "e2e4"))
        let r8 = lane.receive(game("b"), theirsWins: false)
        #expect(!r8)
        let r9 = lane.receive(game("b", "d2d4"), theirsWins: true)
        #expect(r9)
        #expect(lane.game == game("b", "d2d4"))
    }

    @Test func aMoveTheRulesForbidIsRefused() {
        var lane = TrialLane(plays: .white, game: game("a", "e2e4"))
        let r10 = lane.receive(game("a", "e2e4 e2e4"), theirsWins: true)
        #expect(!r10)
        #expect(lane.game == game("a", "e2e4"))
    }

    /// White begins the next game when it's asked to move. If its own move ended this one, nothing will ask.
    @Test func aGameEndedByItsOwnMoveNeedsAnotherAsking() {
        let mated = game("a", "e2e4 f7f6 d2d4 g7g5 d1h5")
        #expect(TrialLane(plays: .white, game: mated).mustGoOn)
        #expect(!TrialLane(plays: .black, game: mated).mustGoOn) // white is the one who begins again
        #expect(!TrialLane(plays: .white, game: game("a", "e2e4")).mustGoOn)
        // Black gave mate: its board reaches white, which is asked then.
        #expect(!TrialLane(plays: .white, game: game("a", "f2f3 e7e5 g2g4 d8h4")).mustGoOn)
    }

    @Test func itMovesByItselfOnlyOnItsOwnTurn() {
        var white = TrialLane(plays: .white, game: game("a"))
        var black = TrialLane(plays: .black, game: game("a"))
        var random = SystemRandomNumberGenerator()
        let r11 = black.moveByItself(using: &random)
        #expect(r11 == false)
        let r12 = white.moveByItself(using: &random)
        #expect(r12 == true)
        #expect(white.game.log.count == 1)
        let r13 = white.moveByItself(using: &random)
        #expect(r13 == false)
    }

    @Test func whiteBeginsANewGameWhenOneHasEnded() {
        let mate = game("a", "f2f3 e7e5 g2g4 d8h4")
        var white = TrialLane(plays: .white, game: mate)
        var black = TrialLane(plays: .black, game: mate)
        var random = SystemRandomNumberGenerator()
        let r14 = black.moveByItself(using: &random)
        #expect(r14 == false)
        let r15 = white.moveByItself(using: &random)
        #expect(r15 == true)
        #expect(white.game.id != "a" && white.game.log.count == 1)
    }
}
