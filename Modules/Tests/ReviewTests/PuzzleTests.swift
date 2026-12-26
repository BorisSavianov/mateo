import ChessCore
import Testing

@testable import Review

@Suite struct PuzzleTests {
    /// White plays e2e4 and then g1f3, where d2d4 was the move. `before` and `after` are the chances around g1f3.
    func puzzles(before: Double, after: Double, second: Double, first: Double = 50) throws -> [Puzzle] {
        try GameReview(input("e2e4 e7e5 g1f3", chances: [first, first, before, after],
                             second: [nil, nil, second], best: ["=", "", "d2d4"])).puzzles
    }

    @Test func aMissedWinBecomesAPuzzle() throws {
        #expect(try puzzles(before: 80, after: 65, second: 55)
            == [Puzzle(at: 3, side: .white, win: true, moves: [move("d2d4")])])
    }

    @Test func soDoesAMissedSave() throws {
        #expect(try puzzles(before: 60, after: 20, second: 39)
            == [Puzzle(at: 3, side: .white, win: false, moves: [move("d2d4")])])
    }

    @Test func theSecondBestMustBeTwentyPointsWorse() throws {
        #expect(try puzzles(before: 80, after: 65, second: 61).isEmpty)
        #expect(try puzzles(before: 60, after: 20, second: 41).isEmpty)
    }

    @Test func onlyAWinOrASaveCounts() throws {
        #expect(try puzzles(before: 80, after: 76, second: 55).isEmpty, "still winning")
        #expect(try puzzles(before: 60, after: 26, second: 39).isEmpty, "not lost")
        #expect(try puzzles(before: 39, after: 10, second: 15).isEmpty, "there was nothing to save")
        #expect(try puzzles(before: 78, after: 72, second: 55).isEmpty, "only an inaccuracy")
    }

    @Test func theLineGoesOnWhileOneMoveStandsOutAndStopsAfterThreeOfYours() throws {
        let start = Puzzle(at: 3, side: .black, win: true, moves: [move("e7e5")])
        let clear = PositionScore(best: score(20), second: score(45))
        let second = try #require(start.extended(reply: move("g1f3"), best: move("b8c6"), scores: clear))
        #expect(second.moves == moves("e7e5 g1f3 b8c6"))
        let close = PositionScore(best: score(20), second: score(39))
        #expect(second.extended(reply: move("f1b5"), best: move("a7a6"), scores: close) == nil)
        let third = try #require(second.extended(reply: move("f1b5"), best: move("a7a6"), scores: clear))
        #expect(third.moves.count == 5)
        #expect(third.extended(reply: move("b5a4"), best: move("g8f6"), scores: clear) == nil)
    }
}
