import ChessCore
import Foundation
import Testing

@Suite struct PGNReaderTests {
    static func read(_ text: String) throws -> PGNFile { try PGN.read(Data(text.utf8)) }

    /// The only game of a file that has nothing wrong with it.
    static func game(_ text: String) throws -> PGNGame {
        let file = try read(text)
        #expect(file.skipped.isEmpty, "\(file.skipped)")
        return try #require(file.games.count == 1 ? file.games[0] : nil, "\(file.games.count) games")
    }

    static func moves(_ line: [PGNMove]) -> String { line.map(\.move.uci).joined(separator: " ") }

    static let chessCom = """
    [Event "Live Chess"]
    [Site "Chess.com"]
    [Date "2026.11.03"]
    [Round "-"]
    [White "Anna_Example"]
    [Black "Ben_Example"]
    [Result "1-0"]
    [UTCDate "2026.11.03"]
    [UTCTime "18:22:05"]
    [WhiteElo "1043"]
    [BlackElo "998"]
    [TimeControl "600+5"]
    [Termination "Anna_Example won by resignation"]
    [Link "https://www.chess.com/game/live/1234567890"]

    1. e4 {[%clk 0:09:59.9]} 1... e5 {[%clk 0:09:58]} 2. Nf3 {[%clk 0:09:50.3]} 2... Nc6
    {[%clk 0:09:40]} 3. Bb5 {[%clk 0:09:45.5]} 1-0

    """

    static let lichess = """
    [Event "Rated Rapid game"]
    [Site "https://lichess.org/AbCd1234"]
    [Date "2026.11.01"]
    [White "carla"]
    [Black "dev"]
    [Result "0-1"]
    [UTCDate "2026.11.01"]
    [UTCTime "00:00:05"]
    [WhiteElo "1841"]
    [BlackElo "?"]
    [TimeControl "420+3"]
    [Termination "Time forfeit"]

    1. e4 { [%eval 0.18] [%clk 0:07:00] } 1... f5?! { [%eval 0.95] [%clk 0:07:00] } { Inaccuracy. } (1... e5 2. Nf3 $14) 2. exf5 { [%eval #-3] [%clk 0:07:01] } 0-1


    """

    @Test func aChessComGame() throws {
        let game = try Self.game(Self.chessCom)
        #expect(Self.moves(game.moves) == "e2e4 e7e5 g1f3 b8c6 f1b5")
        #expect(game.moves.map(\.clock) == [599_900, 598_000, 590_300, 580_000, 585_500])
        #expect(game.moves.allSatisfy { $0.comment == nil && $0.nags.isEmpty && $0.variations.isEmpty })
        #expect(game.outcome == Outcome(.white, .resignation))
        #expect(game.white == "Anna_Example" && game.black == "Ben_Example")
        #expect(game.whiteRating == 1043 && game.blackRating == 998)
        #expect(game.begun == "2026-11-03T18:22:05+00:00")
        #expect(game.timeControl == "600+5")
        #expect(game.start == nil)
        #expect(game.tags.first == PGNTag("Event", "Live Chess"))
        #expect(game.tags.count == 14)
        // Clocks alone are all in the moves, so the text needn't be kept.
        #expect(game.text == nil)
        #expect(game.problems.isEmpty)
    }

    @Test func aLichessGameWithMarksScoresAndAVariation() throws {
        let game = try Self.game(Self.lichess)
        #expect(Self.moves(game.moves) == "e2e4 f7f5 e4f5")
        #expect(game.moves[0].eval == .centipawns(18))
        #expect(game.moves[1].nags == [6])
        #expect(game.moves[1].comment == "Inaccuracy.")
        #expect(game.moves[2].eval == .mate(-3))
        #expect(game.moves[2].clock == 421_000)
        #expect(game.moves[1].variations.count == 1)
        #expect(Self.moves(game.moves[1].variations[0]) == "e7e5 g1f3")
        #expect(game.moves[1].variations[0][1].nags == [14])
        #expect(game.outcome == Outcome(.black, .time))
        #expect(game.blackRating == nil)
        #expect(game.text?.hasPrefix("1. e4 { [%eval 0.18]") == true)
        #expect(game.text?.hasSuffix("2. exf5 { [%eval #-3] [%clk 0:07:01] } 0-1") == true)
    }

    @Test func windowsLineEndingsAByteOrderMarkAndSemicolonComments() throws {
        let text = "\u{FEFF}[Event \"x\"]\r\n[Result \"*\"]\r\n\r\n1. e4 ; best by test\r\n1... e5 {two\r\nlines} *\r\n"
        let game = try Self.game(text)
        #expect(Self.moves(game.moves) == "e2e4 e7e5")
        #expect(game.tags.first == PGNTag("Event", "x"))
        #expect(game.moves[0].comment == "best by test")
        #expect(game.moves[1].comment == "two\nlines")
        #expect(game.text == "1. e4 ; best by test\r\n1... e5 {two\r\nlines} *")
        #expect(game.outcome == nil)
    }

    @Test func escapedQuotesAndBackslashesInTags() throws {
        let game = try Self.game(#"""
        [Event "The \"big\" one, C:\\chess"]
        [White "O"Brien"]

        1. d4 *
        """#)
        #expect(game.tags[0].value == #"The "big" one, C:\chess"#)
        #expect(game.white == #"O"Brien"#)
    }

    @Test func severalGamesWithAndWithoutTags() throws {
        let file = try Self.read("1. e4 e5 1-0\n\n1. d4 d5 0-1\n[Event \"c\"]\n1. c4 1/2-1/2\n[Event \"d\"]\n\n1. f4 *")
        #expect(file.games.map { Self.moves($0.moves) } == ["e2e4 e7e5", "d2d4 d7d5", "c2c4", "f2f4"])
        #expect(file.games.map(\.outcome) == [Outcome(.white, .other), Outcome(.black, .other), Outcome(.draw, .agreement), nil])
        #expect(file.found == 4 && file.skipped.isEmpty)
    }

    @Test func glyphsNumbersAndGluedMovesAreRead() throws {
        let game = try Self.game("1.e4! e5?? 2 . Nf3 !? Nc6 $2 3. Bb5 +- a6 N 4.Ba4 Nf6 5. 0-0 Be7 = e.p. 6. Re1 1-0")
        #expect(Self.moves(game.moves) == "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1")
        #expect(game.moves.map(\.nags) == [[1], [4], [5], [2], [], [], [], [], [], [], []])
        #expect(game.text != nil)
    }

    @Test func commentsBeforeBetweenAndAfter() throws {
        let game = try Self.game("{intro} 1. e4 {a} {b} ({why} 1. d4 {c}) {after} e5 *  {bye}")
        #expect(game.comment == "intro")
        #expect(game.moves[0].comment == "a\nb\nafter")
        #expect(game.moves[0].variations[0][0].commentBefore == "why")
        #expect(game.moves[0].variations[0][0].comment == "c")
        #expect(game.moves[1].comment == "bye")
        #expect(game.text?.hasSuffix("{bye}") == true)
    }

    @Test func nestedVariationsBranchFromTheMoveTheyReplace() throws {
        let game = try Self.game("1. e4 e5 (1... c5 2. Nf3 (2. Nc3 Nc6) d6) (1... e6) 2. Nf3 *")
        let reply = game.moves[1]
        #expect(reply.variations.map(Self.moves) == ["c7c5 g1f3 d7d6", "e7e6"])
        #expect(reply.variations[0][1].variations.map(Self.moves) == ["b1c3 b8c6"])
        #expect(Self.moves(game.moves) == "e2e4 e7e5 g1f3")
    }

    @Test func commandsTheAppDoesNotKnowStayInTheComment() throws {
        let game = try Self.game("1. e4 {[%clk 0:00:03.45] [%emt 0:00:01] [%cal Ge2e4]} e5 {[%clk soon]} *")
        #expect(game.moves[0].clock == 3450)
        #expect(game.moves[0].comment == "[%emt 0:00:01] [%cal Ge2e4]")
        #expect(game.moves[1].clock == nil && game.moves[1].comment == "[%clk soon]")
        #expect(game.text != nil)
    }

    @Test func aPositionFromFEN() throws {
        let fen = "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 3 20"
        let game = try Self.game("[SetUp \"1\"]\n[FEN \"\(fen)\"]\n[Variant \"From Position\"]\n\n20... O-O-O 21. 0-0 *")
        #expect(game.start?.fen == fen)
        #expect(Self.moves(game.moves) == "e8c8 e1g1")
    }

    @Test func aFENWithoutItsCounters() throws {
        let game = try Self.game("[FEN \"4k3/8/8/8/8/8/8/4K2R w K -\"]\n\n1. O-O *")
        #expect(Self.moves(game.moves) == "e1g1")
    }

    @Test func theSavedTextReadsBackToTheSameMoves() throws {
        let game = try Self.game(Self.lichess)
        let text = try #require(game.text)
        let again = try #require(PGN.moves(in: text, from: game.start ?? .start))
        #expect(again.moves == game.moves)
        #expect(again.comment == game.comment)
    }

    @Test func textThatIsNotUTF8IsReadAsLatin1() throws {
        var bytes = Data("[White \"Andr".utf8)
        bytes.append(0xE9)
        bytes.append(Data("\"]\n\n1. e4 *\n\n[White \"André\"]\n\n1. d4 *".utf8))
        let file = try PGN.read(bytes)
        #expect(file.games.map(\.white) == ["André", "André"])
    }

    /// A broken file can put one command inside another. What is left must not turn into a command later.
    @Test func aCommandInsideACommand() throws {
        let game = try Self.game("1. e4 {[%eval 6.42 [%clk 0:01:10.5]]} *")
        #expect(game.moves[0].clock == 70_500)
        #expect(game.moves[0].eval == .centipawns(642))
        #expect(game.moves[0].comment == nil)
    }

    /// An empty line and then a tag ends a comment that was cut off, so none is kept inside one.
    @Test func aCommentKeepsNoEmptyLineBeforeABracket() throws {
        let game = try Self.game("1. e4 {a\n\n\n[see below]\n\nb} *")
        #expect(game.moves[0].comment == "a\n[see below]\n\nb")
    }

    // MARK: Damage, limits and what is left out

    @Test func aDamagedGameIsReportedAndTheRestIsStillRead() throws {
        let file = try Self.read("""
        [Event "1"]

        1. e4 *

        [Event "2"]

        1. e4 e5 2. Nf3 Nc6 3. Bxc6 *

        [Event "3"]

        1. d4 *
        """)
        #expect(file.games.map { $0.tags[0].value } == ["1", "3"])
        #expect(file.found == 3)
        #expect(file.skipped == [PGNProblem(game: 2, line: 7, kind: .illegalMove, move: 3, text: "Bxc6")])
    }

    @Test func aBrokenVariationCostsOnlyThatVariation() throws {
        let file = try Self.read("1. e4 e5 (1... Ke6 2. d4 (2. c4) Nf6) 2. Nf3 *")
        let game = try #require(file.games.first)
        #expect(Self.moves(game.moves) == "e2e4 e7e5 g1f3")
        #expect(game.moves[1].variations.isEmpty)
        #expect(game.problems.map(\.kind) == [.illegalMove])
        #expect(game.text?.contains("Ke6") == true)
    }

    @Test(arguments: [
        ("1. e4 {never closed", PGNProblem.Kind.unclosedComment),
        ("1. e4 e5 (1... c5 *", .unclosedVariation),
        ("1. Nxe9 *", .unreadable),
        ("1. e4 e5 -- *", .illegalMove),
        ("[Event \"x\"]\n\n*", .noMoves),
        ("[FEN \"8/8/8/8/8/8/8/8 w - - 0 1\"]\n\n1. e4 *", .badStart),
        ("[FEN \"4k3/8/8/8/8/8/8/4K3 w - - 9999999999999999999 1\"]\n\n1. Kd2 *", .badStart),
        ("[FEN \"4k3/8/8/8/8/8/8/4K3 w - - 0 9223372036854775807\"]\n\n1. Kd2 *", .badStart),
        ("[FEN \"4k3/8/8/8/8/QQQQ1QQQ/PPPPPPPP/4K3 w - - 0 1\"]\n\n1. Kd2 *", .badStart),
        ("[Variant \"Chess960\"]\n\n1. e4 *", .variant("Chess960")),
    ])
    func whatIsLeftOutSaysWhy(text: String, kind: PGNProblem.Kind) throws {
        let file = try Self.read(text)
        #expect(file.games.isEmpty)
        #expect(file.skipped.map(\.kind) == [kind])
    }

    @Test func anUnclosedCommentDoesNotSwallowTheNextGame() throws {
        let file = try Self.read("""
        [Event "1"]

        1. e4 {cut off

        [Event "2"]

        1. d4 {[%clk 0:01:00]} *
        """)
        #expect(file.games.map { $0.tags[0].value } == ["2"])
        #expect(file.skipped.map(\.kind) == [.unclosedComment])
        #expect(file.games[0].moves[0].clock == 60_000)
    }

    @Test func strayBracketsAndBadTagsAreNoted() throws {
        let file = try Self.read("[White Anna]\n[Black \"Ben\"]\n\n1. e4 ) e5 *")
        let game = try #require(file.games.first)
        #expect(Self.moves(game.moves) == "e2e4 e7e5")
        #expect(game.black == "Ben" && game.white == nil)
        #expect(game.problems.map(\.kind) == [.badTag, .strayParenthesis])
    }

    static func shuffles(_ halfMoves: Int) -> String {
        (0..<halfMoves).map { ["Nf3", "Nf6", "Ng1", "Ng8"][$0 % 4] }.joined(separator: " ")
    }

    @Test func twoThousandHalfMovesFitAndOneMoreDoesNot() throws {
        #expect(try Self.game(Self.shuffles(2000) + " *").moves.count == 2000)
        let file = try Self.read(Self.shuffles(2001) + " *\n\n1. e4 *")
        #expect(file.skipped.map(\.kind) == [.tooManyMoves])
        #expect(file.games.count == 1)
    }

    static func nested(_ depth: Int) -> String {
        var text = "1. e4 e5"
        // Each level replaces the move before it with the other of two replies.
        for level in 0..<depth { text += " (1... " + (level.isMultiple(of: 2) ? "c5" : "e6") }
        return text + String(repeating: ")", count: depth) + " *"
    }

    @Test func fiftyLevelsOfVariationsFitAndOneMoreDoesNot() throws {
        #expect(try Self.read(Self.nested(50)).games.count == 1)
        #expect(try Self.read(Self.nested(51)).skipped.map(\.kind) == [.tooDeep])
        #expect(try Self.read(String(repeating: "(", count: 100_000)).skipped.map(\.kind) == [.tooDeep])
    }

    @Test func aGameOfMoreThan250KilobytesIsLeftOut() throws {
        let long = "1. e4 {" + String(repeating: "a", count: 250_000) + "} *"
        let file = try Self.read(long + "\n\n1. d4 *")
        #expect(file.skipped.map(\.kind) == [.tooLong])
        #expect(file.games.map { Self.moves($0.moves) } == ["d2d4"])
    }

    @Test func aHugeCommentAheadOfTheTagsCostsNoGame() throws {
        let header = "{" + String(repeating: "a", count: 260_000) + "}\n\n"
        #expect(try Self.game(header + "[Event \"x\"]\n\n1. e4 *").comment == nil)
    }

    @Test func gamesBeyondTwentyThousandAreCounted() throws {
        let file = try Self.read(String(repeating: "1. e4 *\n", count: 20_003))
        #expect(file.games.count == 20_000)
        #expect(file.found == 20_003)
        #expect(file.skipped.map(\.kind) == [.tooManyGames(3)])
    }

    @Test func aFileOfMoreThan50MegabytesIsRefused() {
        #expect(throws: PGN.ReadError.fileTooLarge) { try PGN.read(Data(count: 50_000_001)) }
    }

    @Test func nothingIsFoundInAnEmptyFile() throws {
        for text in ["", "  \n\n", "\u{FEFF}", "% only an escape line\n", "{only a comment}"] {
            let file = try Self.read(text)
            #expect(file.games.isEmpty && file.skipped.isEmpty && file.found == 0, "\(text)")
        }
    }

    @Test func escapeLinesAreIgnored() throws {
        #expect(try Self.game("% from somewhere\n[Event \"x\"]\n% more\n\n1. e4\n% and here\ne5 *").moves.count == 2)
    }

    @Test func theReaderGivesOneGameAtATimeAndSaysHowFarItIs() throws {
        var reader = try PGNReader(Data("1. e4 *\n\n1. d4 *\n".utf8))
        #expect(reader.progress == 0)
        let (one, progress, two, three) = (reader.next(), reader.progress, reader.next(), reader.next())
        guard case .game(let first) = one else { Issue.record("not a game"); return }
        #expect(Self.moves(first.moves) == "e2e4")
        #expect(progress > 0 && progress < 1)
        #expect(two != nil && three == nil)
        #expect(reader.progress == 1)
    }
}
