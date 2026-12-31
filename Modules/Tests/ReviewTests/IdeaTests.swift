import ChessCore
import Testing

@testable import Review

/// What a hint says before it names a piece.
@Suite struct IdeaTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let fen, line: String
        let idea: Idea
    }

    static let cases = [
        Case(testDescription: "a mate at the end of the line", fen: "6k1/5ppp/8/8/8/8/5PPP/1R4K1 w - - 0 1",
             line: "b1b8", idea: .mate(1)),
        Case(testDescription: "a mate in two", fen: "r5k1/5ppp/8/8/8/8/4RPPP/4R1K1 w - - 0 1",
             line: "e2e8 a8e8 e1e8", idea: .mate(2)),
        Case(testDescription: "a fork behind the material", fen: "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1",
             line: "b5c7 e8d7 c7a8 d7c6", idea: .pattern(.fork)),
        Case(testDescription: "material with no pattern to name", fen: "4k3/8/8/3r4/2B5/8/8/4K3 w - - 0 1",
             line: "e1e2 e8e7 e2e3 e7e6 c4d5 e6d5", idea: .wins(.rook)),
        Case(testDescription: "a piece of yours that a pawn attacks", fen: "4k3/8/8/4p3/3N4/8/8/4K3 w - - 0 1",
             line: "d4b5", idea: .saves(.knight)),
        Case(testDescription: "a check", fen: "4k3/8/8/8/8/8/8/R3K3 w - - 0 1", line: "a1a8", idea: .check),
        Case(testDescription: "nothing forced", fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
             line: "e2e4 e7e5", idea: .quiet),
        Case(testDescription: "no line", fen: "4k3/8/8/8/8/8/8/R3K3 w - - 0 1", line: "", idea: .quiet),
        Case(testDescription: "a move that can't be played", fen: "4k3/8/8/8/8/8/8/R3K3 w - - 0 1",
             line: "a8a1", idea: .quiet),
    ]

    @Test(arguments: cases) func theIdeaIsWhatTheBoardProves(_ test: Case) throws {
        let position = try Position(fen: test.fen)
        #expect(Idea(position, line: moves(test.line)) == test.idea)
    }

    /// Stepping away from an attacker that could simply be taken by something cheaper isn't a rescue, and a piece
    /// that stays attacked isn't saved.
    @Test func aPieceThatStaysAttackedIsNotCalledSaved() throws {
        let position = try Position(fen: "4k3/8/8/4p3/3N4/8/8/4K3 w - - 0 1")
        #expect(Idea(position, line: moves("e1e2")) == .quiet)
    }
}
