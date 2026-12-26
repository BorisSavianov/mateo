import ChessCore
import Testing

@testable import Review

@Suite struct WinningChanceTests {
    @Test func followsTheFormulaFromEitherSide() {
        #expect(Score.centipawns(0).winningChance(for: .white) == 50)
        #expect(abs(Score.centipawns(100).winningChance(for: .white) - 59.102) < 0.001)
        #expect(abs(Score.centipawns(100).winningChance(for: .black) - 40.898) < 0.001)
    }

    @Test func countsBeyondTenPawnsAsTen() {
        let ten = Score.centipawns(1000).winningChance(for: .white)
        #expect(Score.centipawns(2500).winningChance(for: .white) == ten)
        #expect(Score.centipawns(-2500).winningChance(for: .black) == ten)
    }

    @Test func countsAForcedMateAsCertain() {
        #expect(Score.mate(3).winningChance(for: .white) == 100)
        #expect(Score.mate(3).winningChance(for: .black) == 0)
        #expect(Score.mate(-3).winningChance(for: .black) == 100)
    }
}

/// The table of section 14: the first row that fits.
@Suite struct LabelTests {
    @Test(arguments: [(39.0, MoveLabel.blunder), (49, .mistake), (54, .inaccuracy), (56, nil)] as [(Double, MoveLabel?)])
    func slipsGoByTheChanceLost(after: Double, label: MoveLabel?) throws {
        #expect(try labels(input("e2e4", chances: [60, after])) == [label])
    }

    @Test func blacksSlipsAreSeenFromBlacksSide() throws {
        #expect(try labels(input("e2e4 e7e5", chances: [50, 50, 75], best: ["="])) == [nil, .blunder])
    }

    @Test func theEnginesFirstChoiceLosesNothing() throws {
        let review = try GameReview(input("e2e4", chances: [60, 30], best: ["="]))
        #expect(review.moves[0].loss == 0)
        #expect(review.moves[0].label == nil)
    }

    @Test func theOnlyLegalMoveGetsNoLabel() throws {
        let forced = try input("a1b2", from: "7k/8/8/8/8/8/1q6/K7 w - - 0 1", chances: [60, 20])
        #expect(try labels(forced) == [nil])
    }

    @Test func openingLastsAsLongAsEveryMoveStaysInTheList() throws {
        let game = try input("e2e4 e7e5 g1f3 b8c6", chances: [50, 50, 50, 50, 50])
        let after = { (count: Int) in game.moves.prefix(count).reduce(Position.start) { $0.applying($1) } }
        // The position after the third move is not listed; the one after the fourth is, but comes too late.
        let listed = [after(1), after(2), after(4)]
        #expect(try labels(game) { listed.contains($0) } == [.opening, .opening, nil, nil])
    }

    @Test func aSlipStaysASlipInTheOpening() throws {
        #expect(try labels(input("e2e4", chances: [60, 49])) { _ in true } == [.mistake])
    }

    @Test(arguments: [(50.0, MoveLabel.best), (56, nil)] as [(Double, MoveLabel?)])
    func bestNeedsTheSecondMoveFivePointsWorse(second: Double, label: MoveLabel?) throws {
        #expect(try labels(input("e2e4", chances: [60, 60], second: [second], best: ["="])) == [label])
    }

    // MARK: Missed win

    /// White plays e2e4, Black gives something away with e7e5, White lets it go with g1f3.
    func chance(first: Double = 50, gift: Double = 80, after: Double = 65) throws -> MoveLabel? {
        try labels(input("e2e4 e7e5 g1f3", chances: [first, first, gift, after], best: ["="]))[2]
    }

    @Test func aWinLetGoRightAfterTheOpponentsSlipIsAMissedWin() throws {
        #expect(try chance() == .missedWin)
    }

    @Test func missedWinNeedsEveryCondition() throws {
        #expect(try chance(gift: 74, after: 60) == .mistake, "before is under 75")
        #expect(try chance(after: 71) == .inaccuracy, "less than 10 lost")
        #expect(try chance(after: 39) == .blunder, "after is under 40")
        #expect(try chance(first: 72) == .mistake, "the opponent had lost less than 10")
        #expect(try chance(first: 70, gift: 85, after: 64) == .blunder, "more than 5 worse than before the gift")
        #expect(try chance(first: 70, gift: 85, after: 66) == .missedWin)
    }

    // MARK: Strong

    func strong(second: Double = 48, found: Int = 333, lines: [ScoredLine]? = nil) throws -> MoveLabel? {
        let confirmed = lines ?? deep((60, "e2e4"), (48, "d2d4"))
        return try labels(input("e2e4", chances: [60, 60], second: [second], best: ["="], found: [found],
                                deep: [1: confirmed]))[0]
    }

    @Test func strongNeedsItsRulesAndTheSecondPass() throws {
        #expect(try strong() == .strong)
        #expect(try strong(second: 52) == .best, "second only 8 lower")
        #expect(try strong(found: 334) == .best, "found by a third")
        #expect(try strong(lines: []) == .best, "no second pass")
        #expect(try strong(lines: deep((60, "e2e4"), (52, "d2d4"))) == .best, "the second pass finds another good move")
        #expect(try strong(lines: deep((60, "d2d4"), (48, "e2e4"))) == .best, "the second pass prefers another move")
        #expect(try strong(lines: deep((60, "d2d4"), (48, "c2c4"))) == .best, "the move is not among the lines")
    }

    @Test func aRecaptureIsNeverStrong() throws {
        let game = try input("e2e4 d7d5 e4d5 d8d5", chances: [50, 50, 50, 50, 50], second: [nil, nil, nil, 70],
                             best: ["=", "=", "=", "="], found: [500, 500, 500, 100],
                             deep: [4: deep((50, "d8d5"), (70, "g8f6"))])
        #expect(try labels(game)[3] == .best)
    }

    // MARK: Brilliant

    /// 1.Nd2 offers the knight: ...cxd2+ Kxd2 wins Black two points, and Na3 would have kept it.
    let sacrifice = "4k3/8/8/8/8/2p5/8/1N2K3 w - - 0 1"

    func brilliant(before: Double = 60, second: Double = 50, after: Double = 60, choice: String = "=",
                   found: Int = 200, lines: [ScoredLine]? = nil) throws -> MoveLabel? {
        let confirmed = lines ?? deep((60, "b1d2"), (50, "b1a3"))
        return try labels(input("b1d2", from: sacrifice, chances: [before, after], second: [second],
                                best: [choice], found: [found], deep: [1: confirmed]))[0]
    }

    @Test func aSoundSacrificeThatFewFindIsBrilliant() throws {
        #expect(try brilliant() == .brilliant)
    }

    @Test func aMoveThatLosesUnderTwoPointsNeedNotBeTheFirstChoice() throws {
        #expect(try brilliant(after: 59, choice: "b1a3") == .brilliant)
        #expect(try brilliant(after: 57, choice: "b1a3") == nil)
    }

    @Test func brilliantNeedsEveryCondition() throws {
        #expect(try brilliant(before: 49, second: 40, after: 49) == .best, "after is under 50")
        #expect(try brilliant(second: 56) == nil, "second is less than 5 under after")
        #expect(try brilliant(before: 97, second: 90.5, after: 97) == .best, "already winning without it")
        #expect(try brilliant(found: 334) == .best, "found by a third")
    }

    @Test func brilliantWaitsForTheSecondPass() throws {
        #expect(try brilliant(lines: []) == .best)
        #expect(try brilliant(lines: deep((60, "b1a3"), (58.5, "b1d2"))) == .best, "not ahead of the next best")
        #expect(try brilliant(lines: deep((60, "b1d2"), (57, "b1a3"))) == .best, "the next best is nearly as good")
        #expect(try brilliant(lines: deep((49, "b1d2"), (40, "b1a3"))) == .best, "it leaves you worse")
        #expect(try brilliant(lines: deep((97, "b1d2"), (91, "b1a3"))) == .best, "winning without it")
    }

    @Test func noBrilliantWhileInCheck() throws {
        // Ne1 blocks the rook and is lost for nothing, where a king move would have kept the knight.
        let fen = "4k3/8/8/8/8/8/2N5/r5K1 w - - 0 1"
        let game = try input("c2e1", from: fen, chances: [60, 60], second: [50], best: ["="], found: [200],
                             deep: [1: deep((60, "c2e1"), (50, "g1f2"))])
        #expect(try labels(game) == [.best])
    }

    @Test func noBrilliantForAPromotion() throws {
        let fen = "7r/P5k1/8/8/8/8/8/4K3 w - - 0 1"
        let game = try input("a7a8q", from: fen, chances: [60, 60], second: [50], best: ["="], found: [200],
                             deep: [1: deep((60, "a7a8q"), (50, "e1d2"))])
        #expect(try labels(game) == [.best])
    }

    @Test func noBrilliantForARecapture() throws {
        // Black takes on d3; Rxd3 recaptures a knight and offers the rook to the c4 pawn.
        let fen = "4k3/8/8/4n3/2p5/3P4/8/3R2K1 b - - 0 1"
        let game = try input("e5d3 d1d3", from: fen, chances: [40, 60, 60], second: [nil, 50], best: ["=", "="],
                             found: [500, 200], deep: [2: deep((60, "d1d3"), (50, "g1f1"))])
        #expect(try labels(game)[1] == .best)
    }
}

@Suite struct InputTests {
    @Test func refusesFiguresThatDoNotFitTheMoves() throws {
        var short = try input("e2e4", chances: [50, 50])
        short.scores.removeLast()
        #expect(throws: ReviewError.counts) { try GameReview(short) }
    }

    @Test func refusesAMoveThatCannotBePlayed() throws {
        var wrong = try input("e2e4", chances: [50, 50])
        wrong.moves = moves("e2e5")
        #expect(throws: ReviewError.illegalMove(1)) { try GameReview(wrong) }
    }
}
