import Foundation
import GRDB

/// A puzzle as it's stored: `moves` begins with the opponent's move that sets it up.
public struct StoredPuzzle: Sendable, Hashable, Identifiable {
    public let id: String
    public let fen: String
    public let moves: String
    public let rating: Int
    public let deviation: Int
    /// The names of its patterns, such as `fork`, in alphabetical order.
    public let patterns: [String]
}

/// The puzzles in the app's own file, which never changes (Scripts/make-collection.py). The file may have none.
public final class PuzzleCollection: Sendable {
    private let file: DatabaseQueue
    /// The daily list in its fixed order.
    public let dailyList: [String]
    public let isEmpty: Bool

    public init(contentsOf url: URL) throws {
        var configuration = Configuration()
        configuration.readonly = true
        file = try DatabaseQueue(path: url.path, configuration: configuration)
        (dailyList, isEmpty) = try file.read { db in
            guard try db.tableExists("puzzle") else { return ([], true) }
            return (try String.fetchAll(db, sql: "select id from puzzle where daily is not null order by daily"),
                    try !Bool.fetchOne(db, sql: "select exists (select 1 from puzzle)")!)
        }
    }

    /// The IDs of the puzzles rated within `ratings`, daily ones included, by ID.
    public func puzzles(rated ratings: ClosedRange<Int>) throws -> [String] {
        guard !isEmpty else { return [] }
        return try file.read { db in
            try String.fetchAll(db, sql: "select id from puzzle where rating between ? and ? order by id", arguments: [ratings.lowerBound, ratings.upperBound])
        }
    }

    /// The IDs of those of a theme, such as `rookEndgame`, rated within `ratings`, by ID.
    public func puzzles(themed theme: String, rated ratings: ClosedRange<Int>) throws -> [String] {
        guard !isEmpty else { return [] }
        return try file.read { db in
            try String.fetchAll(db, sql: """
                select z.id from puzzle z join puzzle_theme p on p.puzzle = z.id join theme t on t.id = p.theme
                where t.name = ? and z.rating between ? and ? order by z.id
                """, arguments: [theme, ratings.lowerBound, ratings.upperBound])
        }
    }

    public func patterns(of id: String) throws -> [String] {
        guard !isEmpty else { return [] }
        return try file.read { try Self.patterns(id, $0) }
    }

    public func puzzle(_ id: String) throws -> StoredPuzzle? {
        guard !isEmpty else { return nil }
        return try file.read { db in
            guard let row = try Row.fetchOne(db, sql: "select * from puzzle where id = ?", arguments: [id]) else { return nil }
            return StoredPuzzle(id: id, fen: row["fen"], moves: row["moves"], rating: row["rating"], deviation: row["deviation"],
                                patterns: try Self.patterns(id, db))
        }
    }

    private static func patterns(_ id: String, _ db: Database) throws -> [String] {
        try String.fetchAll(db, sql: "select name from theme join puzzle_theme on theme.id = theme where puzzle = ? and pattern = 1 order by name", arguments: [id])
    }
}
