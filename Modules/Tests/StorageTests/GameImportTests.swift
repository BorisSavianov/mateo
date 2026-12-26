import ChessCore
import Foundation
@testable import Storage
import Testing

/// A game as Chess.com writes one.
func pgn(white: String = "Anna", black: String = "Ben", moves: String, result: String = "*", day: Int = 1, site: String = "Chess.com",
         more: String = "", event: String = "Live Chess") -> String {
    """
    [Event "\(event)"]
    [Site "\(site)"]
    [Date "2026.11.\(day < 10 ? "0\(day)" : "\(day)")"]
    [White "\(white)"]
    [Black "\(black)"]
    [Result "\(result)"]
    \(more)
    \(moves) \(result)

    """
}

/// Fool's mate: White loses.
let foolsMate = "1. f3 e5 2. g4 Qh4#"

@Suite struct GameImportTests {
    let folder = Folder(), clock = FakeClock()

    func open() async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now)
    }

    @Test func aFileBecomesGames() async throws {
        let database = try await open()
        let file = pgn(moves: "1. e4 {[%clk 0:09:59.9]} e5 {[%clk 0:09:58]}", result: "1-0",
                       more: "[TimeControl \"600\"]\n[WhiteElo \"1043\"]\n[Termination \"Anna won by resignation\"]")
            + pgn(white: "Cara", black: "Dan", moves: foolsMate, result: "0-1", day: 2)
        let summary = try await database.importGames(Data(file.utf8))
        #expect(summary.found == 2 && summary.added == 2 && summary.known == 0)
        #expect(summary.problems.isEmpty && !summary.stopped)

        let games = try await database.library()
        #expect(games.map(\.white) == ["Cara", "Anna"])
        #expect(games[0].result == .black && games[0].reason == .checkmate && games[0].halfMoves == 4)
        #expect(games[1].kind == .imported && games[1].begun == "2026-11-01" && games[1].you == nil)

        let record = try #require(try await database.game(games[1].id))
        #expect(record.log == "e2e4 e7e5 1-0:resignation")
        #expect(record.left == [599_900, 598_000, nil])
        #expect(record.clock == "600")
        #expect(record.json["white"] == .object(["name": .string("Anna"), "rating": .int(1043)]))
        #expect(record.json["black"] == .object(["name": .string("Ben")]))
        #expect(record.json["pgn"]?["tags"]?.array?.first == .array([.string("Event"), .string("Live Chess")]))
        #expect(record.json["pgn"]?["text"] == nil)
        #expect(record.isFinished && !record.isDeleted)
    }

    @Test func commentsAndVariationsAreKeptAsWritten() async throws {
        let database = try await open()
        _ = try await database.importGames(Data(pgn(moves: "1. e4 {good} (1. d4 d5) e5").utf8))
        let id = try await database.library()[0].id
        let record = try #require(try await database.game(id))
        #expect(record.json["pgn"]?["text"]?.string == "1. e4 {good} (1. d4 d5) e5 *")
    }

    @Test func theSameGameTwiceChangesNothing() async throws {
        let database = try await open()
        let file = Data(pgn(moves: "1. e4 e5", result: "1-0").utf8)
        _ = try await database.importGames(file)
        let summary = try await database.importGames(file)
        #expect(summary.found == 1 && summary.added == 0 && summary.known == 1)
        #expect(try await database.libraryCount() == 1)
    }

    @Test func aLongerGameWithTheSameAddressWins() async throws {
        let database = try await open()
        let link = "[Link \"https://www.chess.com/game/live/1234567890\"]"
        _ = try await database.importGames(Data(pgn(moves: "1. e4 e5", more: link).utf8))
        let longer = try await database.importGames(Data(pgn(moves: "1. e4 e5 2. Nf3", result: "1-0", more: link).utf8))
        #expect(longer.added == 0 && longer.longer == 1)
        let games = try await database.library()
        #expect(games.count == 1 && games[0].halfMoves == 3 && games[0].result == .white)
        // And a shorter one, or one with a result already, changes nothing.
        let shorter = try await database.importGames(Data(pgn(moves: "1. e4", more: link).utf8))
        #expect(shorter.known == 1)
        #expect(try await database.library()[0].halfMoves == 3)
    }

    @Test func anImportBringsADeletedGameBack() async throws {
        let database = try await open()
        let file = Data(pgn(moves: "1. e4 e5").utf8)
        _ = try await database.importGames(file)
        let id = try await database.library()[0].id
        try await database.setDeleted(id, true)
        #expect(try await database.libraryCount() == 0)
        let summary = try await database.importGames(file)
        #expect(summary.restored == 1 && summary.added == 0)
        #expect(try await database.library().map(\.id) == [id])
    }

    @Test func anImportBringsAnEmptiedGameBack() async throws {
        let database = try await open()
        let file = Data(pgn(moves: "1. e4 e5").utf8)
        _ = try await database.importGames(file)
        let id = try await database.library()[0].id
        try await database.setDeleted(id, true)
        clock.set(1_800_000_000 + 31 * 86_400)
        #expect(try await database.emptyExpired(syncing: false) == 1)
        let summary = try await database.importGames(file)
        #expect(summary.added == 1)
        #expect(try await database.library().map(\.id) == [id])
    }

    @Test func whatCantBeReadIsSaidAndTheRestIsAdded() async throws {
        let database = try await open()
        let file = pgn(moves: "1. e4 e5") + pgn(moves: "1. e4 e5 2. Ke3", day: 2) + pgn(moves: "1. d4", day: 3, more: "[Variant \"Atomic\"]")
        let summary = try await database.importGames(Data(file.utf8))
        #expect(summary.found == 3 && summary.added == 1)
        #expect(summary.problems.map(\.game) == [2, 3])
        #expect(summary.problems.first?.kind == .illegalMove && summary.problems.first?.move == 2)
        #expect(summary.problems.last?.kind == .variant("Atomic"))
    }

    @Test func aGameTooLargeForARecordIsLeftOut() async throws {
        let database = try await open()
        // Quotation marks take two bytes each in a record, and a review needs room for every move.
        let shuffle = String(repeating: "Nf3 Nf6 Ng1 Ng8 ", count: 500)
        let comment = "{" + String(repeating: "\"", count: 240_000) + "}"
        let summary = try await database.importGames(Data((pgn(moves: shuffle + comment) + pgn(moves: "1. e4", day: 2)).utf8))
        #expect(summary.added == 1 && summary.tooLarge == [1])
        #expect(try await database.libraryCount() == 1)
    }

    @Test func aFileOverTheLimitIsRefused() async throws {
        let database = try await open()
        await #expect(throws: PGN.ReadError.fileTooLarge) { try await database.importGames(Data(count: PGN.maxFileBytes + 1)) }
    }

    @Test func itAsksWhichPlayerYouAreAndRemembers() async throws {
        let database = try await open()
        let file = pgn(white: "Anna", black: "Me", moves: foolsMate, result: "0-1")
            + pgn(white: "Me", black: "Cara", moves: "1. e4", result: "1-0", day: 2)
            + pgn(white: "Dan", black: "me", moves: "1. d4", result: "1/2-1/2", day: 3)
        let summary = try await database.importGames(Data(file.utf8))
        let first = try #require(summary.players.first)
        #expect(first.name == "Me" && first.games == 3)
        #expect(summary.players.map(\.name).sorted() == ["Anna", "Cara", "Dan", "Me"])
        #expect(try await database.library().allSatisfy { $0.you == nil })

        try await database.setName(first.name, on: first.sites, isYou: true)
        #expect(try await database.library().map(\.you) == [.black, .white, .black])
        // A name already known isn't asked about, in any capitals.
        let more = try await database.importGames(Data(pgn(white: "ME", black: "Eve", moves: "1. c4", day: 4).utf8))
        #expect(more.players.isEmpty)
        #expect(try await database.library()[0].you == .white)
        // And the answer can be taken back.
        try await database.setName(first.name, on: first.sites, isYou: false)
        #expect(try await database.library().allSatisfy { $0.you == nil })
    }

    @Test func nothingToAskWhenNothingIsNew() async throws {
        let database = try await open()
        let file = Data(pgn(moves: "1. e4").utf8)
        _ = try await database.importGames(file)
        #expect(try await database.importGames(file).players.isEmpty)
    }

    @Test func yourSideCanBeChosenForOneGame() async throws {
        let database = try await open()
        _ = try await database.importGames(Data(pgn(white: "Anna", black: "Ben", moves: "1. e4").utf8))
        let id = try await database.library()[0].id
        try await database.setName("Anna", on: [.chessCom], isYou: true)
        #expect(try await database.library()[0].you == .white)
        try await database.setSide(id, .black)
        #expect(try await database.library()[0].you == .black)
        try await database.setSide(id, nil)
        #expect(try await database.library()[0].you == nil)
        #expect(try await database.game(id)?.json["notes"]?["you"]?.array?.first == .string("-"))
    }

    @Test func anImportCanBeStopped() async throws {
        let database = try await open()
        let file = (1...250).map { pgn(white: "Player \($0)", moves: "1. e4", day: $0 % 28 + 1) }.joined()
        let summary = try await Task {
            try await database.importGames(Data(file.utf8)) { _ in withUnsafeCurrentTask { $0?.cancel() } }
        }.value
        #expect(summary.stopped)
        #expect(summary.added > 0 && summary.added < 250)
        #expect(try await database.libraryCount() == summary.added)
    }
}
