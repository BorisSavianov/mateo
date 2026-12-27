import Foundation
import Storage
import Training

/// Your practice in the app's database: the day records, and the puzzles that reviews found in your games.
struct DatabasePractice: PracticeStore {
    let database: GameDatabase
    var now: @Sendable () -> Date = { Date() }

    func practice() async throws -> Practice {
        let rows = try await database.progressRows()
        return Practice(attempts: Attempt.all(rows.attempts), starts: rows.starts.compactMap(ChosenStart.init), own: try await database.ownPuzzles().map {
            PuzzleCard(id: $0.id, fen: $0.fen, line: $0.moves, opponentMovesFirst: false, kind: .own)
        })
    }

    func add(_ note: AttemptNote) async throws {
        try await database.addPractice(.object([
            "t": .string("try"), "p": .string(note.card.id), "r": note.card.rating.map(JSON.int) ?? .null, "rd": note.card.deviation.map(JSON.int) ?? .null,
            "ok": .bool(note.solved), "wrong": note.wrong.map(JSON.string) ?? .null, "ms": .int(note.milliseconds), "how": .string(note.card.kind.rawValue),
        ]), at: now())
    }

    func chooseStart(_ rating: Int) async throws {
        try await database.addPractice(.object(["t": .string("start"), "r": .int(rating)]), at: now())
    }
}
