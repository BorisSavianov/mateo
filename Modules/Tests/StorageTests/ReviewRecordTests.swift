import ChessCore
import Foundation
import GRDB
@testable import Storage
import Testing

private func moves(_ text: String) -> [Move] { text.split(separator: " ").map { Move(uci: String($0))! } }

private func example() throws -> GameRecord { try GameRecord(Data(exampleGame.utf8)) }

private func database(in folder: URL) async throws -> GameDatabase {
    try await GameDatabase.open(in: folder, keptDeviceID: nil, hasKeychain: false)
}

/// As a game gets there: with its moves.
private func add(_ record: GameRecord, to database: GameDatabase) async throws {
    try await database.savePlay(of: record, log: record.log, left: record.left, now: record.now)
}

private func folder() -> URL { URL.temporaryDirectory.appending(path: UUID().uuidString) }

/// What the app would take from a review for the lists. Every test that sets it sets the same, as they run side by side.
private func listFromReviews() {
    GameDatabase.listFigures.withLock { figures in
        figures = { record in
            record.review.map { ListFigures(accuracyWhite: Double($0.level[0]), accuracyBlack: 50, graph: Data([50, 60]), opening: "Bishop's Opening") }
                ?? ListFigures()
        }
    }
}

/// A review's place in the game record, and what the lists take from it (data reference, sections 3 and 6).
@Suite struct ReviewRecordTests {
    @Test func readsTheExamplesReview() throws {
        let record = try example()
        let review = try #require(record.review)
        #expect(review.moves == "03453ca016dc09bb" && record.logFingerprint == review.moves)
        #expect(review.engine == "stockfish-19" && review.net == "1a298aa575a0" && review.maia == "maia3-23m-1")
        #expect(review.size == [300_000, 3_000_000] && review.level == [1230, 1067])
        #expect(review.scores.count == 8 && review.scores[7] == nil)
        #expect(review.scores[6] == StoredReview.Scores(best: .mate(1), second: .centipawns(-266)))
        #expect(review.lines[6] == moves("h5f7") && review.lines[7] == [])
        #expect(review.found[2] == [53, 612])
        #expect(review.key[6]?.count == 3 && review.key[6]?.first?.score == .centipawns(-27))
        #expect(review.puzzles == [])
    }

    @Test func writesTheExamplesReviewAsItWas() throws {
        let record = try example()
        let review = try #require(record.review)
        #expect(review.json().text == record.json["review"]?.text)
    }

    @Test func leavesPuzzlesOutUntilTheyHaveBeenLookedFor() throws {
        var review = try #require(try example().review)
        review.puzzles = nil
        #expect(review.json()["puzzles"] == nil)
        review.puzzles = [StoredReview.Puzzle(at: 6, win: false, moves: moves("g7g6 h5f3 g8f6"))]
        #expect(review.json()["puzzles"]?.text == #"[{"at":6,"moves":"g7g6 h5f3 g8f6","win":false}]"#)
        #expect(StoredReview(review.json()) == review)
    }

    @Test func keepsKeysAnotherVersionWroteBesideAReviewOfTheSameLine() throws {
        let review = try #require(try example().review)
        let older = try JSON(Data(#"{"moves":"03453ca016dc09bb","later":1}"#.utf8))
        #expect(review.json(over: older)["later"] == .int(1))
        let other = try JSON(Data(#"{"moves":"0000000000000000","later":1}"#.utf8))
        #expect(review.json(over: other)["later"] == nil)
    }

    @Test func savesAReviewInItsGame() async throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let database = try await database(in: place)
        var record = try example()
        let review = try #require(record.review)
        record.set("review", .null)
        try await add(record, to: database)
        try await database.saveReview(review, of: record.id)
        #expect(try await database.game(record.id)?.review == review)

        var stale = review
        stale.moves = "0000000000000000"
        await #expect(throws: DatabaseProblem.outdated) { try await database.saveReview(stale, of: record.id) }
    }

    @Test func listsWhatTheAppWorksOutFromAReview() async throws {
        listFromReviews()
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let database = try await database(in: place)
        let record = try example()
        try await add(record, to: database)
        let listed = ListFigures(accuracyWhite: 1230, accuracyBlack: 50, graph: Data([50, 60]), opening: "Bishop's Opening")
        #expect(try await database.listFigures(of: record.id) == listed)
    }

    @Test func givesYourReviewedGamesAndNotTheDeletedOnes() async throws {
        listFromReviews()
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let database = try await database(in: place)
        let record = try example()
        #expect(try await database.reviewedGames().isEmpty)
        try await add(record, to: database)
        let found = try await database.reviewedGames()
        #expect(found.map(\.record.id) == [record.id] && found.map(\.side) == [.white])
        #expect(try await database.reviewedGames(limit: 0).isEmpty)
        try await database.setDeleted(record.id, true)
        #expect(try await database.reviewedGames().isEmpty)
    }

    @Test func keepsAPuzzleFromYourOwnGameOnlyForTheSideThatWasYou() async throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let database = try await database(in: place)
        var record = try example()
        try await add(record, to: database)
        var review = try #require(record.review)
        // The fifth half-move of the current line is White's, who is you; the sixth is Black's.
        review.puzzles = [StoredReview.Puzzle(at: 5, win: true, moves: moves("f1c4")),
                          StoredReview.Puzzle(at: 6, win: false, moves: moves("g7g6 h5f3"))]
        try await database.saveReview(review, of: record.id)
        let own = try await database.pool.read { db in
            try Row.fetchAll(db, sql: """
                select id, game, cast(at as text) as at, cast(win as text) as win, fen, moves, begun from own
                """).map { row in ["id", "game", "at", "win", "fen", "moves", "begun"].map { row[$0] as String? ?? "" } }
        }
        // It starts from the position before the slip: here the one after e4 e5 Qh5 Nc6.
        #expect(own == [["\(record.id):5", record.id, "5", "1",
                         "r1bqkbnr/pppp1ppp/2n5/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 2 3", "f1c4", record.begun ?? ""]])

        // A deleted game offers no puzzles.
        try await database.setDeleted(record.id, true)
        #expect(try await database.pool.read { try Int.fetchOne($0, sql: "select count(*) from own") } == 0)
        try await database.setDeleted(record.id, false)
        #expect(try await database.pool.read { try Int.fetchOne($0, sql: "select count(*) from own") } == 1)
    }

    @Test func keepsYourChessComRating() async throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let database = try await database(in: place)
        #expect(try await database.chessComRating() == nil)
        try await database.setChessComRating(1050)
        #expect(try await database.chessComRating() == 1050)
        try await database.setChessComRating(1100)
        #expect(try await database.chessComRating() == 1100)
        // Clearing the field is an entry of its own, so an older rating doesn't come back.
        try await database.setChessComRating(nil)
        #expect(try await database.chessComRating() == nil)

        let day = try await database.pool.read { db in
            try Row.fetchOne(db, sql: "select name, body, unsent from record where kind = 2").map {
                (name: $0["name"] as String, body: $0["body"] as Data, unsent: $0["unsent"] as Int)
            }
        }
        let name = try #require(day?.name)
        #expect(name.hasPrefix("day-\(database.deviceID)-") && name.count == "day-".count + 8 + 1 + 8)
        #expect(day?.unsent == 1)
        let json = try JSON(try #require(day?.body))
        #expect(json["v"] == .int(1) && json["device"] == .string(database.deviceID))
        #expect(json["day"]?.string?.replacingOccurrences(of: "-", with: "") == String(name.suffix(8)))
        guard case .object(let entries)? = json["e"] else { Issue.record("no entries"); return }
        #expect(entries.count == 3 && entries.keys.allSatisfy { $0.count == 12 })
        #expect(entries.values.contains { $0.array?.first?["t"] == .string("rating") && $0.array?.first?["site"] == .string("chess.com") })
    }
}
