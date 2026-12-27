import Foundation
import GRDB

/// A puzzle that a review found on your side of one of your games.
public struct OwnPuzzleRow: Sendable, Equatable, Identifiable {
    /// `<record ID>:<half-move>`
    public let id: String
    public let game: String
    /// Whether a win was missed, or a save.
    public let win: Bool
    public let fen: String
    public let moves: String
}

extension GameDatabase {
    /// The newest game first, and its puzzles in the order they came up. Deleted games have none.
    public func ownPuzzles() async throws -> [OwnPuzzleRow] {
        try await read { db in
            try Row.fetchAll(db, sql: """
                select own.id, game, win, fen, own.moves from own join library on library.id = game
                where deleted is null order by own.begun desc, game, at
                """).map { OwnPuzzleRow(id: $0[0], game: $0[1], win: $0[2], fen: $0[3], moves: $0[4]) }
        }
    }
}
