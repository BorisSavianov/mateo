import ChessCore
import Testing

@testable import Review

/// What a move you try in a review or a puzzle is called, and why.
@Suite struct TriedMoveTests {
    /// A knight that can step where a pawn takes it.
    private static let knight = "4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1"

    private func line(_ chance: Double, _ text: String) -> ScoredLine { ScoredLine(score: score(chance), moves: moves(text)) }

    @Test(arguments: [(65.2, TriedMove.Name.good), (64.8, .inaccuracy), (59.8, .mistake), (49.8, .blunder)])
    func theNameFollowsTheReviewsThresholds(chance: Double, name: TriedMove.Name) throws {
        let position = try Position(fen: Self.knight)
        let tried = TriedMove(position, move("e1e2"), best: line(70, "e1d2"), after: line(chance, "e8e7"))
        #expect(tried.name == name)
        #expect(tried.counts == (name == .good))
        #expect(abs(tried.loss - (70 - chance)) < 0.1)
    }

    @Test func theFirstChoiceIsBestAndLosesNothing() throws {
        let position = try Position(fen: Self.knight)
        let tried = TriedMove(position, move("e1d2"), best: line(70, "e1d2"), after: line(60, "e8e7"))
        #expect(tried.name == .best && tried.loss == 0 && tried.counts && tried.reason == nil)
        #expect(tried.reply == move("e8e7"))
    }

    @Test func aPieceLeftToBeTakenIsProvedAndTheReplyShown() throws {
        let position = try Position(fen: Self.knight)
        let tried = TriedMove(position, move("c3d5"), best: line(60, "e1e2 e8e7"), after: line(20, "e6d5 e1e2"))
        #expect(tried.name == .blunder && tried.reply == move("e6d5"))
        #expect(tried.reason?.claim == .loses(Reason.Material(taken: [.knight])))
        #expect(tried.reason?.pattern == .leftUnprotected)
    }

    /// Black is mated at once, so there is no position left to search.
    @Test func aMoveThatEndsTheGameNeedsNoSearch() throws {
        let position = try Position(fen: "6k1/5ppp/8/8/8/8/5PPP/1R4K1 w - - 0 1")
        let mate = TriedMove(position, move("b1b8"), best: line(100, "b1b8"), after: nil)
        #expect(mate.name == .best && mate.loss == 0 && mate.reply == nil)
        let other = try Position(fen: "7k/5K2/8/6Q1/8/8/8/8 w - - 0 1")
        let stalemate = TriedMove(other, move("g5g6"), best: line(100, "g5g7"), after: nil)
        #expect(stalemate.name == .blunder && abs(stalemate.loss - 50) < 0.1)
    }

    @Test(arguments: [(20.0, TriedMove.Comparison.better), (59.0, .same), (62.5, .worse)])
    func itIsHeldAgainstTheMoveThatWasPlayed(played: Double, expected: TriedMove.Comparison) throws {
        let position = try Position(fen: Self.knight)
        let tried = TriedMove(position, move("e1e2"), best: line(70, "e1d2"), after: line(60, "e8e7"), played: (move("c3d5"), played))
        #expect(tried.againstPlayed == expected)
    }

    @Test func theMovePlayedIsNotHeldAgainstItself() throws {
        let position = try Position(fen: Self.knight)
        let tried = TriedMove(position, move("c3d5"), best: line(70, "e1d2"), after: line(20, "e6d5"), played: (move("c3d5"), 20))
        #expect(tried.againstPlayed == nil)
    }

    /// Black moves here, and a chance is White's, so the loss is read from the other side.
    @Test func blacksLossIsBlacks() throws {
        let position = try Position(fen: "4k3/8/2n5/8/4P3/8/8/4K3 b - - 0 1")
        let tried = TriedMove(position, move("c6d4"), best: line(30, "c6e5"), after: line(45, "e1e2"))
        #expect(tried.name == .mistake && abs(tried.loss - 15) < 0.1)
    }

    /// Only the deeper look can call the best move Brilliant or Strong, as for a move that was played.
    @Test func findingTheBestMoveEarnsItsPraiseOnlyWithTheDeeperLines() throws {
        // A rook that nothing protects, and only taking it keeps White ahead.
        let fen = "4k3/8/8/3r4/2B5/8/8/4K3 w - - 0 1"
        let start = try Position(fen: fen)
        var figures = ReviewInput(start: start, moves: [move("e1e2")],
                                  scores: [PositionScore(best: score(90), second: score(20)), PositionScore(best: score(20))],
                                  lines: [[move("c4d5")], [move("d5d4")]], found: [500])
        #expect(figures.praise(for: move("c4d5"), at: 1, found: 100) == nil)
        figures.secondPass = [1: deep((90, "c4d5"), (20, "e1e2"))]
        #expect(figures.praise(for: move("c4d5"), at: 1, found: 100) == .strong)
        #expect(figures.praise(for: move("c4d5"), at: 1, found: 800) == nil)  // most players find it
        #expect(figures.praise(for: move("e1e2"), at: 1, found: 100) == nil)  // not the best move
        #expect(figures.praise(for: move("c4d5"), at: 2, found: 100) == nil)  // no such move
    }
}
