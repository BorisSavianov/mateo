import Foundation
import GRDB

/// The patterns of many puzzles at once, from the app's own file, for the results by theme.
public final class PuzzlePatterns: Sendable {
    private let file: DatabaseQueue

    public init(contentsOf url: URL) throws {
        var configuration = Configuration()
        configuration.readonly = true
        file = try DatabaseQueue(path: url.path, configuration: configuration)
    }

    /// The names of the patterns, such as `fork`, for each of `puzzles` that has any. Other themes are left out.
    public func patterns(of puzzles: [String]) throws -> [String: Set<String>] {
        try file.read { db in
            guard try db.tableExists("puzzle_theme") else { return [:] }
            let names = Dictionary(uniqueKeysWithValues: try Row.fetchAll(db, sql: "select id, name from theme where pattern = 1")
                .map { ($0[0] as Int, $0[1] as String) })
            // One list as JSON, because SQLite limits how many values a query can take.
            let rows = try Row.fetchCursor(db, sql: "select puzzle, theme from puzzle_theme where puzzle in (select value from json_each(?))",
                                           arguments: [String(decoding: JSONEncoder().encode(puzzles), as: UTF8.self)])
            var patterns: [String: Set<String>] = [:]
            while let row = try rows.next() {
                if let name = names[row[1]] { patterns[row[0], default: []].insert(name) }
            }
            return patterns
        }
    }
}
