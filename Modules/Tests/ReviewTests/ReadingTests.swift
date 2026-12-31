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
        // One more piece at home is enough, a knight or bishop before a rook or queen.
        #expect(reading.facts.map(\.square.name) == ["g1", "b1"])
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

    @Test func theReadingInWords() {
        let reading = Reading(.start, lines: [line(30, "g1f3 g8f6"), line(-100, "e2e4 e7e5")], played: Move(uci: "a2a3"))
        #expect(reading.text.summary == "The engine's best move here is a piece move. The move played was a pawn move.")
        #expect(reading.text.points.first == "The knight on g1 is still on its starting square.")
        #expect(reading.text.deeds == ["It brings the knight out."])
    }

    @Test func tacticsAndOpeningsSaySoAndNothingElse() throws {
        let check = try read("4k3/8/8/8/8/8/4r3/4K3 w - - 0 1", [])
        #expect(check.text == ReadingText(summary: "Tactics come first here.", points: [], deeds: []))
        let opening = Reading(.start, lines: [], inOpeningList: true)
        #expect(opening.text == ReadingText(summary: "Still in the opening.", points: [], deeds: []))
    }

    @Test(arguments: [
        ("r3k3/1pp5/8/8/8/8/1P1P4/R3K3 w - - 0 1", "The a-file is open."),
        ("r3k3/1pp5/8/8/8/8/1P1P4/1R2K3 w - - 0 1", "The a-file is open, and White has no rook on it."),
        ("4k3/8/8/8/p7/3p4/8/N3K3 w - - 0 1", "The pawn on d3 is passed."),
        ("6k1/5p2/8/7Q/8/8/1B3PPP/6K1 w - - 0 1", "Black's king has little cover, and more pieces aim at it than stand near it."),
        ("4k3/1p4p1/8/8/4P3/5N2/8/4K3 w - - 0 1", "The square d5 is an outpost: no Black pawn can advance to attack it."),
    ])
    func factsInWords(fen: String, sentence: String) throws {
        let position = try Position(fen: fen)
        let sentences = Fact.all(in: position).map { ReadingText.sentence($0, in: position) }
        #expect(sentences.contains(sentence), "\(sentences)")
    }

    @Test func aPieceThatAimsBesideTheKingIsSaidToDoThat() throws {
        let reading = try read("6k1/5ppp/8/8/8/4N3/5PPP/6K1 w - - 0 1", [line(20, "e3f5 g8f8")])
        #expect(reading.text.deeds.contains("It aims a piece at the squares beside the king."))
    }

    @Test func twoGoodMovesAreCalledTheTopMoves() {
        let reading = Reading(.start, lines: [line(30, "g1f3 g8f6"), line(25, "b1c3 g8f6"), line(-100, "e2e4 e7e5")])
        #expect(reading.text.summary == "The engine's top moves here are piece moves.")
    }

    @Test func onlyAPieceFromItsStartingSquareIsBroughtOut() throws {
        let boxed = try read("4k3/8/8/8/8/8/1P6/B3K3 w - - 0 1", [line(20, "b2b3 e8e7 a1d4")])
        #expect(!boxed.deeds.contains { $0.name == "bringsOut" })
        let recapture = try read("4k3/8/8/8/6b1/5N2/8/3QK3 w - - 0 1", [line(0, "e1f2 g4f3 d1f3")])
        #expect(recapture.state == .read && !recapture.deeds.contains { $0.name == "bringsOut" }, "\(recapture)")
    }

    @Test func onlyARookOnTheBackRankTakesAFile() throws {
        for (fen, moves) in [("4k3/pp4pp/8/8/8/8/PP4PP/Q3K3 w - - 0 1", "a1d1 e8e7"),
                             ("4k3/pp4pp/8/R7/8/8/PP4PP/4K3 w - - 0 1", "a5d5 e8e7")] {
            #expect(!(try read(fen, [line(20, moves)])).deeds.contains { $0.name == "takesFile" }, "\(moves)")
        }
    }

    @Test func aRecaptureIsNotATradeYouMake() throws {
        let reading = try read("7k/8/2b2n2/8/4B3/2N5/8/4R1K1 w - - 0 1", [line(0, "g1f2 c6e4 c3e4 f6e4 e1e4")])
        #expect(reading.state == .read && !reading.deeds.contains { $0.name == "trades" }, "\(reading)")
    }

    @Test func tradingLikeForLikeIsSaidOnce() {
        #expect(ReadingText.sentence(.trades(.queen, .queen)) == "It trades queens.")
        #expect(ReadingText.sentence(.trades(.bishop, .knight)) == "It trades a bishop for a knight.")
    }

    @Test func aPieceAwayFromHomeWithNowhereToGo() throws {
        let position = try Position(fen: "4k3/8/8/8/8/8/1P6/B3K3 w - - 0 1")
        let fact = try #require(Fact.all(in: position).first { $0.kind == .idle })
        #expect(ReadingText.sentence(fact, in: position) == "The bishop on a1 has no safe square.")
    }
}
