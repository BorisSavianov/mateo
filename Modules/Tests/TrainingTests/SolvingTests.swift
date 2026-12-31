import ChessCore
import Testing
@testable import Training

@Suite struct SolvingTests {
    private func move(_ uci: String) -> Move { Move(uci: uci)! }

    /// As in the Lichess collection: the opponent's move comes first, then yours, and so on.
    private func backRank() throws -> PuzzleSolving {
        try PuzzleSolving(fen: "4r1k1/5ppp/8/8/8/8/5PPP/3R2K1 b - - 0 1", line: "e8e2 d1d8 e2e8 d8e8", opponentMovesFirst: true)
    }

    /// Either rook mates on the eighth rank.
    private func twoMates(_ line: String = "d1d8") throws -> PuzzleSolving {
        try PuzzleSolving(fen: "6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", line: line, opponentMovesFirst: false)
    }

    @Test func playsTheOpponentsOpeningMove() throws {
        let puzzle = try backRank()
        #expect(puzzle.opening == move("e8e2"))
        #expect(puzzle.position == puzzle.start.applying(move("e8e2")))
        #expect(puzzle.verdict == nil && !puzzle.isOver)
    }

    @Test func yourOwnPuzzleStartsWithYourMove() throws {
        let puzzle = try twoMates()
        #expect(puzzle.opening == nil)
        #expect(puzzle.position == puzzle.start)
    }

    @Test func answersARightMoveAndIsSolvedByTheLast() throws {
        var puzzle = try backRank()
        #expect(puzzle.play(move("d1d8")) == .right(reply: move("e2e8")))
        #expect(puzzle.position.piece(on: Square("e8")!)?.side == .black)
        #expect(puzzle.verdict == nil)
        #expect(puzzle.play(move("d8e8")) == .solved)
        #expect(puzzle.isOver)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: true, wrong: nil))
    }

    /// The first wrong move fails the puzzle. You can try on, but the attempt is already written.
    @Test func theFirstWrongMoveFailsIt() throws {
        var puzzle = try backRank()
        let before = puzzle.position
        #expect(puzzle.play(move("h2h3")) == .wrong)
        #expect(puzzle.position == before)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: "h2h3"))
        #expect(puzzle.play(move("g2g3")) == .wrong)
        #expect(puzzle.play(move("d1d8")) == .right(reply: move("e2e8")))
        #expect(puzzle.play(move("d8e8")) == .solved)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: "h2h3"))
    }

    @Test(arguments: ["a1a8", "d1d8"])
    func anyMoveThatMatesAtOnceIsRight(uci: String) throws {
        var puzzle = try twoMates()
        #expect(puzzle.play(move(uci)) == .solved)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: true, wrong: nil))
    }

    /// Even where the stored line goes on: there's nothing left to reply with.
    @Test func aMateEndsALongerLine() throws {
        var puzzle = try twoMates("g2g3 h7h6 d1d8")
        #expect(puzzle.play(move("a1a8")) == .solved)
        #expect(puzzle.isOver)
    }

    @Test func aStalemateIsNoMate() throws {
        var puzzle = try PuzzleSolving(fen: "7k/5K2/8/6Q1/8/8/8/8 w - - 0 1", line: "g5g7", opponentMovesFirst: false)
        #expect(puzzle.play(move("g5g6")) == .wrong)
        #expect(puzzle.play(move("g5g7")) == .solved)
    }

    @Test func thePromotionMustBeTheStoredOne() throws {
        var puzzle = try PuzzleSolving(fen: "8/4P1k1/8/8/8/8/8/4K3 w - - 0 1", line: "e7e8q", opponentMovesFirst: false)
        #expect(puzzle.play(move("e7e8r")) == .wrong)
        #expect(puzzle.play(move("e7e8q")) == .solved)
        #expect(puzzle.verdict?.wrong == "e7e8r")
    }

    @Test func anIllegalMoveCountsForNothing() throws {
        var puzzle = try backRank()
        #expect(puzzle.play(move("d1e2")) == .ignored)
        #expect(puzzle.play(move("e2e8")) == .ignored)  // the opponent's rook
        #expect(puzzle.verdict == nil)
    }

    @Test func showingTheSolutionFailsIt() throws {
        var puzzle = try backRank()
        _ = puzzle.play(move("d1d8"))
        #expect(puzzle.showSolution() == [move("d8e8")])
        #expect(puzzle.isOver)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: nil))
        #expect(puzzle.play(move("d8e8")) == .ignored)
    }

    @Test func showingTheSolutionKeepsWhatWasAlreadyDecided() throws {
        var failed = try backRank()
        _ = failed.play(move("h2h3"))
        #expect(failed.showSolution() == [move("d1d8"), move("e2e8"), move("d8e8")])
        #expect(failed.verdict?.wrong == "h2h3")

        var solved = try twoMates()
        _ = solved.play(move("d1d8"))
        #expect(solved.showSolution() == [])
        #expect(solved.verdict == PuzzleSolving.Verdict(solved: true, wrong: nil))
    }

    @Test(arguments: [
        ("not a position", "e2e4", false),
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "", false),
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "d1d8", true),          // only the opening move
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "g2g3 h7h6", false),     // ends with a reply
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "g2g3 h7h6 d1d9", false),
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "g2g3 g2g4 d1d8", false),  // not legal
        ("6k1/5ppp/8/8/8/8/5PPP/R2R2K1 w - - 0 1", "d1d8 g8h8 d8h8", false),  // goes on after mate
    ])
    func refusesAPuzzleThatDoesntPlayThrough(fen: String, line: String, opponentFirst: Bool) {
        #expect(throws: PuzzleSolving.Invalid.self) {
            try PuzzleSolving(fen: fen, line: line, opponentMovesFirst: opponentFirst)
        }
    }

    /// A hint fails the puzzle as a wrong move does, and you can still solve it.
    @Test func aHintCountsAsMissed() throws {
        var puzzle = try backRank()
        #expect(puzzle.rest == [move("d1d8"), move("e2e8"), move("d8e8")])
        puzzle.noteHint()
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: nil) && !puzzle.isOver)
        #expect(puzzle.play(move("d1d8")) == .right(reply: move("e2e8")))
        #expect(puzzle.rest == [move("d8e8")])
        #expect(puzzle.play(move("d8e8")) == .solved)
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: nil))
    }

    /// The first thing that fails it is what is written.
    @Test func aHintAfterAWrongMoveOrTheEndChangesNothing() throws {
        var puzzle = try backRank()
        #expect(puzzle.play(move("h2h3")) == .wrong)
        puzzle.noteHint()
        #expect(puzzle.verdict == PuzzleSolving.Verdict(solved: false, wrong: "h2h3"))
        var solved = try twoMates()
        #expect(solved.play(move("d1d8")) == .solved)
        solved.noteHint()
        #expect(solved.verdict == PuzzleSolving.Verdict(solved: true, wrong: nil) && solved.rest.isEmpty)
    }
}
