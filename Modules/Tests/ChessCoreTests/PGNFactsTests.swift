import ChessCore
import Foundation
import Testing

/// Record IDs, dates and the way a game ended.
@Suite struct PGNFactsTests {
    static func game(_ tags: [(String, String)], _ moves: String = "1. e4 e5 *") throws -> PGNGame {
        let text = tags.map { "[\($0.0) \"\($0.1)\"]\n" }.joined() + "\n" + moves
        return try PGNReaderTests.game(text)
    }

    // MARK: Record IDs, with the test values of the data reference, section 19

    @Test func theIDFromALichessAddress() throws {
        for site in ["https://lichess.org/AbCd1234", "lichess.org/AbCd1234", "https://lichess.org/game/AbCd1234",
                     "https://lichess.org/AbCd1234/black", "https://lichess.org/AbCd1234wxyz", "http://www.lichess.org/AbCd1234#12"] {
            #expect(try Self.game([("Site", site)]).recordID == "2626b416147a22784067656e322848b4", "\(site)")
        }
    }

    @Test func theIDFromAChessComAddress() throws {
        for link in ["https://www.chess.com/game/live/1234567890", "https://chess.com/live/game/1234567890",
                     "https://www.chess.com/analysis/game/live/1234567890?tab=review"] {
            #expect(try Self.game([("Link", link)]).recordID == "d8fa920425ac491ef154614ec9dc330f", "\(link)")
        }
        let daily = try Self.game([("Link", "https://www.chess.com/game/daily/1234567890")]).recordID
        #expect(daily != "d8fa920425ac491ef154614ec9dc330f" && daily.count == 32)
    }

    static let anna = [("White", "Anna"), ("Black", "Ben"), ("Date", "2026.11.01"), ("Time", "18:22:05"), ("Result", "*")]
    static let annasID = "7a9c004de6f1c10fae4e060c2dc7496c"

    @Test func theIDFromTheGameItself() throws {
        #expect(try Self.game(Self.anna).recordID == Self.annasID)
    }

    @Test(arguments: ["https://lichess.org/analysis", "https://lichess.org/tournament/8MH6fqwH", "https://lichess.org/study/abcdefgh",
                      "https://lichess.org/abc", "https://notlichess.org/AbCd1234", "Chess.com", "https://example.com/lichess.org/AbCd1234"])
    func anAddressThatIsNotAGameIsNotUsed(site: String) throws {
        #expect(try Self.game(Self.anna + [("Site", site)]).recordID == Self.annasID)
    }

    @Test func ourOwnTagComesFirst() throws {
        let id = "50d858e0985ecc7f60418aaf0cc5ab58"
        let tags = [("Link", "https://www.chess.com/game/live/1"), ("RecordId", id)]
        #expect(try Self.game(tags).recordID == id)
        #expect(try Self.game([("RecordId", id.uppercased())]).recordID == id)
        // Anything but 32 hex digits isn't ours.
        #expect(try Self.game(Self.anna + [("RecordId", "../../etc")]).recordID == Self.annasID)
    }

    // MARK: When it was played

    @Test(arguments: [
        ([("UTCDate", "2026.11.01"), ("UTCTime", "00:00:05"), ("Date", "2026.10.31")], "2026-11-01T00:00:05+00:00"),
        ([("Date", "2026.11.03"), ("StartTime", "9:05:00"), ("Time", "10:00:00")], "2026-11-03T09:05:00"),
        ([("Date", "2026.11.03"), ("Time", "18:22:05")], "2026-11-03T18:22:05"),
        ([("Date", "2026.11.03")], "2026-11-03"),
        ([("Date", "2026.11.??"), ("Time", "18:22:05")], "2026-11"),
        ([("Date", "2026.??.??")], "2026"),
        ([("Date", "2026.13.40")], "2026"),
        ([("UTCDate", "????.??.??"), ("Date", "2025.01.02")], "2025-01-02"),
        ([("Date", "????.??.??")], nil),
        ([("Date", "yesterday"), ("Time", "18:22:05")], nil),
        ([], nil),
    ] as [([(String, String)], String?)])
    func begun(tags: [(String, String)], expected: String?) throws {
        #expect(try Self.game(tags).begun == expected)
    }

    @Test(arguments: [("600+5", "600+5"), ("180", "180"), ("1/86400", "1/86400"), ("40/9000:300", "40/9000:300"),
                      ("-", nil), ("?", nil), ("", nil), ("ten minutes", nil)] as [(String, String?)])
    func timeControl(tag: String, expected: String?) throws {
        #expect(try Self.game([("TimeControl", tag)]).timeControl == expected)
    }

    // MARK: How it ended

    static let mate = "1. f3 e5 2. g4 Qh4#"
    static let open = "1. e4 e5"
    static let stale = "[FEN \"k7/2Q5/8/8/8/8/8/6K1 w - - 0 1\"]\n1. Qb6"
    static let bare = "[FEN \"4k3/8/8/8/8/8/3q4/4K3 w - - 0 1\"]\n1. Kxd2"
    static let threefold = "1. Nf3 Nc6 2. Ng1 Nb8 3. Nf3 Nc6 4. Ng1 Nb8"
    static let fifty = "[FEN \"4k3/8/8/8/8/8/8/R3K3 w - - 99 80\"]\n1. Ra2"
    static let loneKing = "[FEN \"4k3/pppp4/8/8/8/8/8/4K3 w - - 0 1\"]\n1. Kd1"

    @Test(arguments: [
        (mate, "0-1", "Normal", Outcome(.black, .checkmate)),
        (mate, "0-1", nil, Outcome(.black, .checkmate)),
        (mate, "*", nil, Outcome(.black, .checkmate)),
        // The file's result counts, even against the board.
        (mate, "1-0", "Normal", Outcome(.white, .resignation)),
        (stale, "1/2-1/2", "Normal", Outcome(.draw, .stalemate)),
        (bare, "1/2-1/2", nil, Outcome(.draw, .material)),
        (threefold, "1/2-1/2", "Normal", Outcome(.draw, .repetition)),
        // Lichess leaves claiming to the players, so a game can be lost after the third repetition.
        (threefold, "0-1", "Normal", Outcome(.black, .resignation)),
        (threefold + " 5. e4", "1-0", "Normal", Outcome(.white, .resignation)),
        (fifty, "1/2-1/2", "Normal", Outcome(.draw, .fifty)),
        (open, "1-0", "Normal", Outcome(.white, .resignation)),
        (open, "1/2-1/2", "Normal", Outcome(.draw, .agreement)),
        (open, "1/2-1/2", nil, Outcome(.draw, .agreement)),
        (open, "1-0", nil, Outcome(.white, .other)),
        (open, "0-1", "Time forfeit", Outcome(.black, .time)),
        (loneKing, "1/2-1/2", "Time forfeit", Outcome(.draw, .timeMaterial)),
        (open, "1-0", "Abandoned", Outcome(.white, .other)),
        (open, "0-1", "Rules infraction", Outcome(.black, .other)),
        (open, "1-0", "Anna won by resignation", Outcome(.white, .resignation)),
        (open, "0-1", "Ben won on time", Outcome(.black, .time)),
        (open, "1-0", "Anna won - game abandoned", Outcome(.white, .other)),
        (open, "1-0", "resignation won by checkmate", Outcome(.white, .other)),
        (open, "1/2-1/2", "Game drawn by agreement", Outcome(.draw, .agreement)),
        (loneKing, "1/2-1/2", "Game drawn by timeout vs insufficient material", Outcome(.draw, .timeMaterial)),
        // A rule the board doesn't bear out isn't recorded as that rule.
        (open, "1/2-1/2", "Game drawn by repetition", Outcome(.draw, .other)),
        (open, "1/2-1/2", "Game drawn by 50-move rule", Outcome(.draw, .other)),
        (loneKing, "1/2-1/2", "Insufficient material", Outcome(.draw, .timeMaterial)),
        (open, "1/2-1/2", "Insufficient material", Outcome(.draw, .other)),
        (open, "1-0", "Game drawn by agreement", Outcome(.white, .other)),
        (open, "*", "Unterminated", nil),
        (open, "*", nil, nil),
    ] as [(String, String, String?, Outcome?)])
    func howItEnded(moves: String, result: String, termination: String?, expected: Outcome?) throws {
        var tags = "[Result \"\(result)\"]\n"
        if let termination { tags += "[Termination \"\(termination)\"]\n" }
        let game = try PGNReaderTests.game(tags + moves + " " + result)
        #expect(game.outcome == expected)
    }

    @Test func theResultAfterTheMovesServesWhenTheTagIsMissing() throws {
        #expect(try PGNReaderTests.game("1. e4 e5 0-1").outcome == Outcome(.black, .other))
        #expect(try PGNReaderTests.game("[Result \"*\"]\n1. e4 e5 1-0").outcome == Outcome(.white, .other))
    }
}
