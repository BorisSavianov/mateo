import ChessCore
import Foundation
import Testing

@Suite struct PGNWriterTests {
    static func move(_ uci: String) -> Move { Move(uci: uci)! }

    static func read(_ text: String) throws -> PGNGame { try PGNReaderTests.game(text) }

    @Test func aGameFromTheApp() throws {
        let game = PGNGame(
            tags: [PGNTag("White", "You"), PGNTag("Black", "Computer (about 1000)"), PGNTag("Date", "2027.01.05"),
                   PGNTag("TimeControl", "600+0"), PGNTag("RecordId", "50d858e0985ecc7f60418aaf0cc5ab58")],
            moves: [
                PGNMove(Self.move("e2e4"), clock: 598_700),
                PGNMove(Self.move("e7e5"), clock: 595_200, eval: .centipawns(23),
                        variations: [[PGNMove(Self.move("c7c5"), nags: [1], comment: "Sicilian")]]),
                PGNMove(Self.move("g1f3"), clock: 600_000, eval: .mate(-2)),
            ],
            outcome: Outcome(.white, .resignation))
        #expect(game.pgn == """
        [Event "?"]
        [Site "?"]
        [Date "2027.01.05"]
        [Round "?"]
        [White "You"]
        [Black "Computer (about 1000)"]
        [Result "1-0"]
        [TimeControl "600+0"]
        [RecordId "50d858e0985ecc7f60418aaf0cc5ab58"]
        [Termination "White won by resignation"]

        1. e4 {[%clk 0:09:58.7]} 1... e5 {[%eval 0.23] [%clk 0:09:55.2]} (1... c5 $1
        {Sicilian}) 2. Nf3 {[%eval #-2] [%clk 0:10:00]} 1-0

        """)
    }

    static let rich = #"""
    [Event "rich"]
    [Site "?"]
    [Date "2026.??.??"]
    [Round "?"]
    [White "A \"quoted\" \\ name"]
    [Black "?"]
    [Result "*"]
    [SetUp "1"]
    [FEN "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 3 20"]
    [Annotator "nobody"]

    {Before the game.} 20... O-O-O $3 ( {Or else} 20... O-O 21. Ra2 (21. Ke2 Rfe8+ {check}) ) 21. O-O
    {A comment that goes on for long enough that the line it is on can't hold all of it [%cal Ge2e4]
    and a second line of it} 21... Kb8 *
    """#

    /// Writing what was read, and reading that again, changes nothing but the added ID.
    @Test(arguments: [PGNReaderTests.chessCom, PGNReaderTests.lichess, rich, "1. f3 e5 2. g4 Qh4# 0-1"])
    func readWriteReadIsTheSame(source: String) throws {
        let first = try Self.read(source)
        let written = first.pgn
        let second = try Self.read(written)
        #expect(second.moves == first.moves)
        #expect(second.comment == first.comment)
        #expect(second.start == first.start)
        #expect(second.outcome == first.outcome)
        #expect(second.recordID == first.recordID)
        #expect((second.white, second.black, second.begun) == (first.white, first.black, first.begun))
        #expect((second.whiteRating, second.blackRating, second.timeControl) == (first.whiteRating, first.blackRating, first.timeControl))
        // The file's own tags are all there, unchanged.
        for tag in first.tags { #expect(second.tags.contains(tag), "\(tag)") }
        #expect(second.tag("RecordId") == first.recordID)
        // And from here on it stays exactly as it is.
        #expect(second.pgn == written)
        #expect(try Self.read(second.pgn) == second)
    }

    @Test func randomGamesSurvive() throws {
        var random = RandomGames(seed: 1)
        for _ in 0..<150 {
            let game = random.game()
            let written = game.pgn
            let read = try Self.read(written)
            try #require(read.moves == game.moves, "\(written)")
            try #require(read.comment == game.comment, "\(written)")
            try #require(read.outcome == game.outcome, "\(written)")
            for tag in game.tags where tag.name != "Result" { try #require(read.tags.contains(tag)) }
            try #require(read.pgn == written)
        }
    }

    @Test(arguments: [
        Outcome(.white, .resignation), Outcome(.black, .resignation), Outcome(.white, .time), Outcome(.black, .time),
        Outcome(.draw, .agreement), Outcome(.draw, .timeMaterial), Outcome(.draw, .other), Outcome(.white, .other),
        Outcome(.black, .other), nil,
    ] as [Outcome?])
    func everyWayToEndComesBack(outcome: Outcome?) throws {
        var game = PGNGame(moves: [PGNMove(Self.move("e2e4")), PGNMove(Self.move("e7e5"))], outcome: outcome)
        #expect(try Self.read(game.pgn).outcome == outcome)
        // Whatever the file said before.
        game.tags = [PGNTag("Termination", "Time forfeit")]
        #expect(try Self.read(game.pgn).outcome == outcome)
    }

    @Test(arguments: [PGNFactsTests.mate, PGNFactsTests.stale, PGNFactsTests.bare, PGNFactsTests.threefold, PGNFactsTests.fifty])
    func gamesTheBoardEndedComeBack(moves: String) throws {
        let first = try Self.read(moves + " *")
        #expect(first.outcome != nil)
        #expect(try Self.read(first.pgn).outcome == first.outcome)
    }

    @Test func clocksKeepEveryDigit() throws {
        let clocks = [0, 7, 999, 1000, 1050, 59_999, 3_600_000, 90 * 3_600_000 + 100]
        let moves = ["g1f3", "g8f6", "f3g1", "f6g8", "g1f3", "g8f6", "f3g1", "f6g8"]
        let game = PGNGame(moves: zip(moves, clocks).map { PGNMove(Self.move($0), clock: $1) })
        #expect(try Self.read(game.pgn).moves.map(\.clock) == clocks)
        #expect(game.pgn.contains("[%clk 0:00:00.007]"))
        #expect(game.pgn.contains("[%clk 90:00:00.1]"))
    }

    @Test func wordsThatWouldBreakTheFileAreMadeSafe() throws {
        let game = PGNGame(
            tags: [PGNTag("Event", "line\nbreak \\ \"quote\""), PGNTag("bad name", "x")],
            comment: "a } brace\n\n[Event \"not a game\"]",
            moves: [PGNMove(Self.move("e2e4"), comment: "}{")])
        let read = try Self.read(game.pgn)
        #expect(read.tag("Event") == "line break \\ \"quote\"")
        #expect(read.tag("bad name") == nil)
        #expect(read.comment == "a ) brace\n[Event \"not a game\"]")
        #expect(read.moves[0].comment == "){")
    }

    @Test func aMoveThatIsNotLegalEndsItsLine() throws {
        let game = PGNGame(moves: [
            PGNMove(Self.move("e2e4"), variations: [[PGNMove(Self.move("a1a5"))]]),
            PGNMove(Self.move("e2e4")), PGNMove(Self.move("d7d5")),
        ])
        #expect(try Self.read(game.pgn).moves.map(\.move.uci) == ["e2e4"])
    }

    @Test func linesStayShort() throws {
        var random = RandomGames(seed: 7)
        let game = random.game(length: 200, annotated: false)
        #expect(game.pgn.split(separator: "\n").allSatisfy { $0.count <= 79 })
    }

    @Test func severalGamesInOneFile() throws {
        var random = RandomGames(seed: 3)
        let games = (0..<5).map { _ in random.game(length: 20) }
        let file = try PGN.read(Data(PGN.write(games).utf8))
        #expect(file.skipped.isEmpty)
        #expect(file.games.map(\.moves) == games.map(\.moves))
    }
}
