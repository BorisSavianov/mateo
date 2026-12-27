import ChessCore
import Foundation
@testable import Storage
import Testing

@Suite struct GameLibraryTests {
    let folder = Folder(), clock = FakeClock()

    func open() async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now)
    }

    func openings() throws -> OpeningNames {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../..")
        return try OpeningNames(contentsOf: root.appending(path: "App/Collection.sqlite").standardizedFileURL)
    }

    /// Four games, of which "Me" is one side in three: a win, a loss, a draw and another's loss by Black.
    func filled() async throws -> GameDatabase {
        let database = try await open()
        let file = pgn(white: "Me", black: "Anna", moves: "1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6", result: "1-0", day: 4,
                       event: "Club night")
            + pgn(white: "Me", black: "Ben", moves: foolsMate, result: "0-1", day: 3)
            + pgn(white: "Cara", black: "Me", moves: "1. d4 d5", result: "1/2-1/2", day: 2)
            + pgn(white: "Dan", black: "Eve", moves: "1. c4", result: "0-1", day: 1)
        _ = try await database.importGames(Data(file.utf8))
        try await database.setName("Me", on: [.chessCom], isYou: true)
        return database
    }

    func who(_ database: GameDatabase, _ filter: LibraryFilter) async throws -> [String] {
        try await database.library(filter).map { "\($0.white)-\($0.black)" }
    }

    @Test func listedLatestFirstAndUndatedLast() async throws {
        let database = try await open()
        let undated = "[White \"Zed\"]\n[Black \"Yan\"]\n\n1. a4 *\n\n"
        _ = try await database.importGames(Data((undated + pgn(moves: "1. e4", day: 2) + pgn(moves: "1. d4", day: 9)).utf8))
        #expect(try await database.library().map(\.begun) == ["2026-11-09", "2026-11-02", nil])
        #expect(try await database.library(from: 1, limit: 1).map(\.begun) == ["2026-11-02"])
        #expect(try await database.libraryCount() == 3)
    }

    @Test func wonNeverFindsAGameYouLost() async throws {
        let database = try await filled()
        #expect(try await who(database, .init(words: "won")) == ["Me-Anna"])
        #expect(try await who(database, .init(words: "lost")) == ["Me-Ben"])
        #expect(try await who(database, .init(words: "drew")) == ["Cara-Me"])
        #expect(try await who(database, .init(words: "draw")) == ["Cara-Me"])
        #expect(try await who(database, .init(words: "Black won")) == ["Me-Ben", "Dan-Eve"])
        #expect(try await who(database, .init(words: "white won")) == ["Me-Anna"])
    }

    @Test func wordsFindNamesEventsSitesAndSeveralAtOnce() async throws {
        let database = try await filled()
        #expect(try await who(database, .init(words: "ann")) == ["Me-Anna"])
        #expect(try await who(database, .init(words: "club")) == ["Me-Anna"])
        #expect(try await who(database, .init(words: "chess.com")).count == 4)
        #expect(try await who(database, .init(words: "me lost")) == ["Me-Ben"])
        #expect(try await who(database, .init(words: "  \"* (")).count == 4)
        #expect(try await who(database, .init(words: "nobody")).isEmpty)
        #expect(try await database.libraryCount(.init(words: "me")) == 3)
    }

    @Test func openingsAreNamedAndSearchable() async throws {
        let database = try await filled()
        try await database.nameOpenings(openings())
        let games = try await database.library()
        #expect(games[0].opening == "Italian Game: Two Knights Defense")
        #expect(try await who(database, .init(words: "italian")) == ["Me-Anna"])
        #expect(try await who(database, .init(words: "C55")) == ["Me-Anna"])
        #expect(try await database.openingFamilies().contains("Italian Game"))
        #expect(try await who(database, .init(opening: "Italian Game")) == ["Me-Anna"])
        // Saving a game again keeps it findable once the names are filled in again.
        try await database.setSide(games[0].id, .black)
        try await database.nameOpenings(openings())
        #expect(try await who(database, .init(words: "italian")) == ["Me-Anna"])
    }

    @Test func filteredByResultAndTime() async throws {
        let database = try await filled()
        _ = try await database.importGames(Data("[Site \"Chess.com\"]\n[White \"Old\"]\n[Black \"Me\"]\n[Date \"2025.01.05\"]\n\n1. e4 0-1\n\n".utf8))
        #expect(try await who(database, .init(result: .won)) == ["Me-Anna", "Old-Me"])
        #expect(try await who(database, .init(result: .lost)) == ["Me-Ben"])
        #expect(try await who(database, .init(result: .drawn)) == ["Cara-Me"])
        #expect(try await who(database, .init(period: "2025")) == ["Old-Me"])
        #expect(try await who(database, .init(period: "2026-11")).count == 4)
        #expect(try await who(database, .init(words: "me", result: .won, period: "2026")) == ["Me-Anna"])
        #expect(try await database.months() == ["2026-11", "2025-01"])
    }

    @Test func oneLineCanBeAskedFor() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4 0-1:resignation", left: [1, nil], now: [1, 1])
        #expect(try await database.libraryGame("a")?.label == 1000)
        #expect(try await database.libraryGame("b") == nil)
    }

    @Test func unfinishedGamesAreNotListed() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: [1, 1])
        #expect(try await database.libraryCount() == 0)
        try await database.savePlay(of: newGame("a"), log: "e2e4 0-1:resignation", left: [1, nil], now: [1, 1])
        let games = try await database.library()
        #expect(games.map(\.id) == ["a"])
        #expect(games[0].you == .white && games[0].result == .black)
    }

    @Test func aDeletedUnfinishedGameComesBackComplete() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5 <2 d2d4", left: [1, 2, nil, 3], now: [4, 5])
        let before = try #require(try await database.game("a"))
        try await database.setDeleted("a", true)
        #expect(try await database.unfinished().isEmpty)
        let deleted = try await database.recentlyDeleted()
        #expect(deleted.map(\.id) == ["a"] && deleted[0].daysLeft == 30)

        clock.set(1_800_000_000 + 10 * 86_400 + 5)
        #expect(try await database.recentlyDeleted()[0].daysLeft == 20)
        try await database.setDeleted("a", false)
        #expect(try await database.recentlyDeleted().isEmpty)
        #expect(try await database.unfinished().map(\.id) == ["a"])
        var after = try #require(try await database.game("a"))
        after.set("del", try #require(before.json["del"]))
        #expect(after == before)
    }

    @Test func thirtyDaysAfterDeletingOnlyATraceIsLeft() async throws {
        let database = try await open()
        _ = try await database.importGames(Data(pgn(moves: "1. e4").utf8))
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: [1, 1])
        let imported = try await database.library()[0].id
        try await database.setDeleted(imported, true)
        clock.set(1_800_000_000 + 20 * 86_400)
        try await database.setDeleted("a", true)
        #expect(try await database.emptyExpired(syncing: false) == 0)

        clock.set(1_800_000_000 + 30 * 86_400 + 60)
        // With syncing on, a deletion iCloud doesn't have yet waits.
        #expect(try await database.emptyExpired(syncing: true) == 0)
        #expect(try await database.emptyExpired(syncing: false) == 1)
        #expect(try await database.recentlyDeleted().map(\.id) == ["a"])
        let trace = try #require(try await database.game(imported))
        #expect(trace.json.text.count < 200 && trace.isEmptied && trace.isDeleted)
        try await database.setDeleted(imported, false)
        #expect(try await database.libraryCount() == 0)
    }

    @Test func theListsAreRebuiltAsTheyWere() async throws {
        var database: GameDatabase? = try await filled()
        let before = try await database!.library()
        try await database!.pool.write { try $0.execute(sql: "update state set value = '0' where key = 'derived'") }
        try close(&database)
        let again = try await open()
        #expect(try await again.library() == before)
        #expect(try await again.library(.init(words: "won")).count == 1)
    }

    /// Set MATEO_LIBRARY_GAMES=20000 to measure what the lists take on this machine.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MATEO_LIBRARY_GAMES"] != nil))
    func speedOfALargeLibrary() async throws {
        let count = try #require(Int(ProcessInfo.processInfo.environment["MATEO_LIBRARY_GAMES"] ?? ""))
        var database: GameDatabase? = try await open()
        let moves = "1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6 8. c3 O-O 9. h3 Nb8 10. d4 Nbd7"
        let file = Data((0..<count).map {
            pgn(white: $0 % 2 == 0 ? "Me" : "Player \($0 % 500)", black: $0 % 2 == 0 ? "Player \($0 % 300)" : "Me",
                moves: moves, result: ["1-0", "0-1", "1/2-1/2"][$0 % 3], day: $0 % 28 + 1,
                more: "[Link \"https://www.chess.com/game/live/\($0)\"]")
        }.joined().utf8)
        let time = ContinuousClock()
        func took(_ what: String, _ work: () async throws -> Void) async throws {
            let duration = try await time.measure { try await work() }
            print("SPEED \(count): \(what) \(duration)")
        }
        try await took("import") { _ = try await database!.importGames(file) }
        try await took("who you are") { try await database!.setName("Me", on: [.chessCom], isYou: true) }
        let names = try openings()
        try await took("name openings") { try await database!.nameOpenings(names) }
        for _ in 0..<2 {
            try await took("open list") { _ = try await database!.library() ; _ = try await database!.libraryCount() }
            try await took("search common") { _ = try await database!.library(.init(words: "player 12")) }
            try await took("search count") { _ = try await database!.libraryCount(.init(words: "me won")) }
            try await took("filtered") { _ = try await database!.library(.init(result: .lost, period: "2026-11", opening: "Ruy Lopez")) }
            try await took("last page") { _ = try await database!.library(from: count - 200) }
            try await took("months and openings") { _ = try await database!.months(); _ = try await database!.openingFamilies() }
        }
        try await took("one more game") { _ = try await database!.importGames(Data(pgn(moves: "1. b4").utf8)) }
        try await took("export") { _ = try await database!.exportPGN() }
        // Stepping, in a game as long as one may be.
        let knights = (0..<500).map { "\(2 * $0 + 1). Nf3 Nf6 \(2 * $0 + 2). Ng1 Ng8" }.joined(separator: " ")
        _ = try await database!.importGames(Data(pgn(white: "Longest", moves: knights, result: "*").utf8))
        let id = try #require(try await database!.library(.init(words: "longest")).first).id
        var replay: GameReplay?
        try await took("open the longest game") { replay = try await database!.game(id).flatMap(GameReplay.init) }
        let longest = try #require(replay)
        #expect(longest.moves.count == 2000)
        try await took("2,000 steps through it") { for ply in 1...2000 { _ = longest.game(at: ply) } }
        try await database!.pool.write { try $0.execute(sql: "update state set value = '0' where key = 'derived'") }
        try close(&database)
        try await took("rebuild on opening") { database = try await open() }
    }
}
