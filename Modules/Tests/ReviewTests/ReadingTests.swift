import ChessCore
import Testing

@testable import Review

private func line(_ centipawns: Int, _ text: String) -> ScoredLine {
    ScoredLine(score: .centipawns(centipawns), moves: moves(text))
}

/// What a quiet position and the engine's best lines say about each other.
@Suite struct ReadingTests {
    private func read(_ fen: String, _ lines: [ScoredLine]) throws -> Reading {
        Reading(try Position(fen: fen), lines: lines)
    }

    @Test func tacticsSpeakFirst() throws {
        let fork = try read("r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", [line(500, "b5c7 e8d7 c7a8 d7c6")])
        #expect(fork.state == .tactics && fork.facts.isEmpty && fork.moves == nil && fork.deeds.isEmpty)
        #expect(try read("4k3/8/8/8/8/8/4r3/4K3 w - - 0 1", []).state == .tactics)
    }

    @Test func aMateInTheLineIsTactics() {
        let mate = ScoredLine(score: .mate(3), moves: moves("g1f3 g8f6"))
        #expect(Reading(.start, lines: [mate]).state == .tactics)
    }

    @Test func aKnownOpeningIsLeftAlone() {
        let reading = Reading(.start, lines: [line(30, "g1f3 g8f6")], inOpeningList: true)
        #expect(reading.state == .opening && reading.facts.isEmpty)
    }

    @Test func piecesPawnsOrEither() {
        let pieces = Reading(.start, lines: [line(30, "g1f3 g8f6"), line(25, "b1c3 g8f6"), line(-100, "e2e4 e7e5")],
                             played: Move(uci: "a2a3"))
        #expect(pieces.moves == .pieces && pieces.played == .pawns)
        let either = Reading(.start, lines: [line(30, "g1f3 g8f6"), line(25, "e2e4 e7e5")], played: Move(uci: "a2a3"))
        #expect(either.moves == .either && either.played == nil)
        let pawns = Reading(.start, lines: [line(30, "e2e4 e7e5"), line(28, "d2d4 d7d5"), line(-100, "g1f3 g8f6")])
        #expect(pawns.moves == .pawns)
    }

    @Test func aKnightIsBroughtOut() {
        let reading = Reading(.start, lines: [line(30, "g1f3 g8f6")])
        #expect(reading.deeds == [.bringsOut(.knight, from: Square("g1")!)])
        #expect(reading.facts.count == 3 && reading.facts.first?.square == Square("g1"))
        #expect(reading.line == moves("g1f3 g8f6"))
    }

    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let fen, line: String
        let deed: Reading.Deed
    }

    static let cases = [
        Case(testDescription: "takes a file", fen: "4k3/pp4pp/8/8/8/8/PP4PP/R3K3 w - - 0 1", line: "a1d1 e8e7",
             deed: .takesFile(3)),
        Case(testDescription: "breaks", fen: "4k3/8/8/3p4/8/1P6/2P1K3/8 w - - 0 1", line: "c2c4 d5c4 b3c4 e8e7",
             deed: .breaks(Move(uci: "c2c4")!)),
        Case(testDescription: "trades", fen: "7k/1p6/2b5/8/4B3/3P4/8/4K3 w - - 0 1", line: "e4c6 b7c6 e1e2 h8g7",
             deed: .trades(.bishop, .bishop)),
        Case(testDescription: "pushes the passed pawn", fen: "4k3/8/8/1P6/8/8/8/4K3 w - - 0 1",
             line: "b5b6 e8d7 e1e2 d7c8", deed: .pushesPasser(Square("b6")!)),
        Case(testDescription: "brings the king in", fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", line: "e1d2 e8e7 d2d3 e7e6",
             deed: .kingComes),
        Case(testDescription: "gains space", fen: "4k3/3p4/8/8/8/3P4/8/4K3 w - - 0 1", line: "d3d4 e8e7",
             deed: .gainsSpace),
        Case(testDescription: "closes in", fen: "6k1/5ppp/8/8/8/4N3/5PPP/6K1 w - - 0 1", line: "e3f5 g8f8",
             deed: .closesIn),
    ]

    @Test(arguments: cases) func whatTheLineDoes(_ test: Case) throws {
        let reading = try read(test.fen, [line(20, test.line)])
        #expect(reading.state == .read && reading.deeds.contains(test.deed), "\(reading.deeds)")
        #expect(reading.deeds.count <= 2)
    }

    @Test func oneLineOrNoneIsEnough() {
        #expect(Reading(.start, lines: [line(30, "g1f3 g8f6")]).moves == .pieces)
        let none = Reading(.start, lines: [])
        #expect(none.state == .read && none.moves == nil && none.deeds.isEmpty && !none.facts.isEmpty)
    }

    @Test func aLineThatCannotBePlayedSaysNothingFromIt() {
        let reading = Reading(.start, lines: [line(30, "e1e8")])
        #expect(reading.deeds.isEmpty && reading.moves == nil)
    }
}
