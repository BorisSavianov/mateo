import ChessCore
import Testing
@testable import Training

@Suite struct OwnPuzzleTests {
    private func move(_ uci: String) -> Move { Move(uci: uci)! }

    /// The winning chances are the mover's: with the best move, after the move played, with the second best.
    @Test(arguments: [
        (90.0, 60.0, 60.0, OwnPuzzle.Missed.win),
        (75.0, 74.9, 55.0, .win),
        (90.0, 10.0, 70.0, .win),
        (74.9, 24.9, 54.9, .save),
        (40.0, 0.0, 20.0, .save),
    ])
    func aMissedWinOrSaveMakesAPuzzle(before: Double, after: Double, second: Double, missed: OwnPuzzle.Missed) {
        #expect(OwnPuzzle.missed(before: before, after: after, second: second) == missed)
    }

    @Test(arguments: [
        (90.0, 75.0, 30.0),   // still winning
        (90.0, 30.0, 70.1),   // the second best is nearly as good
        (74.9, 25.0, 30.0),   // not lost
        (39.9, 0.0, 10.0),    // there was little to save
    ])
    func otherSlipsMakeNone(before: Double, after: Double, second: Double) {
        #expect(OwnPuzzle.missed(before: before, after: after, second: second) == nil)
    }

    @Test func aPositionWithOnlyOneMoveMakesNone() {
        #expect(OwnPuzzle.missed(before: 90, after: 10, second: nil) == nil)
    }

    @Test func theLineGoesOnWhileYourMoveStaysFarAhead() {
        var line = OwnPuzzle.Line(from: .start, first: move("e2e4"))
        #expect(line.moves == [move("e2e4")])
        #expect(line.search == Position.start.applying(move("e2e4")))
        line.found(move("e7e5"), best: 50, second: 49)  // the reply: its figures don't matter
        line.found(move("g1f3"), best: 80, second: 60)
        #expect(line.moves == ["e2e4", "e7e5", "g1f3"].map(move))
        line.found(move("b8c6"), best: 20, second: 19)
        line.found(move("f1b5"), best: 80, second: 60.1)
        #expect(line.moves == ["e2e4", "e7e5", "g1f3"].map(move))
        #expect(line.search == nil)
    }

    @Test func theLineHasAtMostThreeMovesOfYours() {
        var line = OwnPuzzle.Line(from: .start, first: move("e2e4"))
        for uci in ["e7e5", "g1f3", "b8c6", "f1c4"] { line.found(move(uci), best: 90, second: 10) }
        #expect(line.moves == ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4"].map(move))
        #expect(line.search == nil)
    }

    /// The only legal move has no second best to come close, so the line goes on through it.
    @Test func aForcedMoveOfYoursStaysInTheLine() {
        var line = OwnPuzzle.Line(from: .start, first: move("e2e4"))
        line.found(move("e7e5"), best: 50, second: 49)
        line.found(move("g1f3"), best: 80, second: nil)
        #expect(line.moves.count == 3)
    }

    @Test func theLineEndsWithTheGame() throws {
        var mate = OwnPuzzle.Line(from: try Position(fen: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"), first: move("d1d8"))
        #expect(mate.search == nil && mate.moves == [move("d1d8")])
        mate.found(move("g8f8"), best: 50, second: 10)
        #expect(mate.moves == [move("d1d8")])
    }

    /// Otherwise whoever drives the searches would ask for the same position for ever.
    @Test func aMoveThatCantBePlayedEndsTheLine() {
        var line = OwnPuzzle.Line(from: .start, first: move("e2e4"))
        line.found(move("e2e4"), best: 50, second: 40)
        #expect(line.search == nil && line.moves == [move("e2e4")])
    }

    /// A line is what the solver plays: it starts with your move.
    @Test func theLineSolvesAsAPuzzleOfYourOwn() throws {
        var line = OwnPuzzle.Line(from: try Position(fen: "4r1k1/5ppp/8/8/8/8/4rPPP/3R2K1 w - - 0 1"), first: move("d1d8"))
        line.found(move("e8d8"), best: 50, second: 10)
        line.found(move("g2g3"), best: 60, second: 30)
        let text = line.moves.map(\.uci).joined(separator: " ")
        var puzzle = try PuzzleSolving(fen: "4r1k1/5ppp/8/8/8/8/4rPPP/3R2K1 w - - 0 1", line: text, opponentMovesFirst: false)
        #expect(puzzle.play(move("d1d8")) == .right(reply: move("e8d8")))
        #expect(puzzle.play(move("g2g3")) == .solved)
    }
}
