import ChessCore
import Testing

@testable import Review

/// The game against the computer in section 19 of the data reference, with its stored figures.
@Suite struct ExampleTests {
    /// The log `e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7`, with the takeback applied.
    let played = moves("e2e4 e7e5 d1h5 b8c6 f1c4 g8f6 h5f7")

    var figures: ReviewInput {
        let scores: [PositionScore?] = [
            .init(best: .centipawns(41), second: .centipawns(20)), .init(best: .centipawns(23), second: .centipawns(22)),
            .init(best: .centipawns(32), second: .centipawns(10)), .init(best: .centipawns(-24), second: .centipawns(-22)),
            .init(best: .centipawns(-23), second: .centipawns(-85)), .init(best: .centipawns(-17), second: .centipawns(-3)),
            .init(best: .mate(1), second: .centipawns(-266)), nil,
        ]
        let lines = ["e2e4 c7c5 g1f3 b8c6 c2c3 g8f6", "e7e5 g1f3 b8c6 d2d4 e5d4 f3d4",
                     "g1f3 b8c6 f1c4 g8f6 f3g5 d7d5 e4d5 c6b4 e1g1 h7h6 g5f3 e5e4",
                     "d7d6 f1c4 g7g6 h5d1 g8f6 d2d3 f8g7 g1f3 c7c6 e1g1 b7b5 c4b3", "f1c4 g7g6 h5f3 g8f6 g1e2 f8g7",
                     "g7g6 h5f3 g8f6 g1e2 c6a5 d2d3 d7d6 h2h3 a5c4 d3c4 f8g7", "h5f7", ""].map(moves)
        return ReviewInput(start: .start, moves: played, scores: scores, lines: lines,
                           found: [680, 623, 53, 448, 789, 72, 778])
    }

    @Test func labelsTheGame() throws {
        let review = try GameReview(figures)
        #expect(review.moves.map(\.label) == [nil, nil, .inaccuracy, nil, .best, .blunder, .best])
        #expect((review.moves[2].loss * 10).rounded() == 52)
        #expect((review.moves[5].loss * 10).rounded() == 516)
        #expect(review.keyMoments == [6])
        #expect(review.puzzles.isEmpty)
        #expect(review.accuracy == nil)
    }

    @Test func givesTheDocumentsAccuracyWhenItsShortnessIsIgnored() throws {
        let review = try GameReview(figures)
        let chances = figures.scores.map { $0?.best.winningChance(for: .white) ?? 100 }
        let accuracy = Accuracy(chances: chances, losses: review.moves.map(\.loss), first: .white)
        #expect((accuracy.white * 10).rounded() == 909)
        #expect((accuracy.black * 10).rounded() == 191)
    }
}
