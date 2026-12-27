import Foundation
import GRDB

/// A counted game against the computer, as the strength estimate needs it (data reference, section 13).
public struct CountedGameRow: Sendable, Equatable {
    public let id: String
    /// Maia-3's setting and the style, which give the opponent's base label.
    public let setting: Int
    public let style: String
    /// 1 if you won, 0.5 for a draw, 0 if you lost.
    public let score: Double
    /// In milliseconds since 1970, or 0 if the record has no time that can be true.
    public let ended: Int
}

/// One attempt at a puzzle (data reference, section 4).
public struct AttemptRow: Sendable, Equatable {
    public let puzzle: String
    public let rating: Int?
    public let deviation: Int?
    public let solved: Bool
    public let wrong: String?
    public let milliseconds: Int
    /// `session`, `daily`, `again` or `own`.
    public let how: String
    /// The device's local date, such as `2027-01-05`.
    public let day: String
    public let stamp: Stamp
}

/// A rating you chose or entered. Nil where you cleared the field.
public struct RatingRow: Sendable, Equatable {
    public let rating: Int?
    public let stamp: Stamp
}

/// What the strength estimate and the opponents' labels follow from.
public struct StrengthRows: Sendable, Equatable {
    public let games: [CountedGameRow]
    /// Your Chess.com rapid ratings as you entered them.
    public let entered: [RatingRow]
}

/// What the Progress screen's figures follow from, all from one moment. The attempts and
/// ratings are in the order of their stamps.
public struct ProgressRows: Sendable, Equatable {
    public let attempts: [AttemptRow]
    /// The puzzle ratings chosen to start at.
    public let starts: [RatingRow]
    public let games: [CountedGameRow]
    public let entered: [RatingRow]
}

extension GameDatabase {
    // MARK: Reading

    public func progressRows() async throws -> ProgressRows {
        do {
            return try await pool.read { db in
                ProgressRows(attempts: try Self.attempts(db), starts: try Self.ratings(.start, db),
                             games: try Self.countedGames(db), entered: try Self.ratings(.rating, db))
            }
        } catch {
            throw DatabaseProblem(error)
        }
    }

    /// Only what the New game screen needs.
    public func strengthRows() async throws -> StrengthRows {
        do {
            return try await pool.read { StrengthRows(games: try Self.countedGames($0), entered: try Self.ratings(.rating, $0)) }
        } catch {
            throw DatabaseProblem(error)
        }
    }

    private static func countedGames(_ db: Database) throws -> [CountedGameRow] {
        // A game that ends before its first move isn't kept, so one without a move is damaged.
        let rows = try Row.fetchCursor(db, sql: """
            select id, setting, ifnull(style, 'natural'), result, you, ended from library
            where counted = 1 and deleted is null and result is not null and you is not null and moves > 0
            """)
        var games: [CountedGameRow] = []
        while let row = try rows.next() {
            let result: Int = row[3], you: Int = row[4], seconds: Double = row[5]
            games.append(CountedGameRow(id: row[0], setting: row[1], style: row[2], score: result == 2 ? 0.5 : result == you ? 1 : 0,
                                        ended: milliseconds(seconds) ?? 0))
        }
        return games
    }

    private static func attempts(_ db: Database) throws -> [AttemptRow] {
        let rows = try Row.fetchCursor(db, sql: """
            select puzzle, rating, deviation, solved, wrong, ms, how, day, at, device from entry where kind = \(EntryKind.attempt.rawValue)
            order by at, device
            """)
        var attempts: [AttemptRow] = []
        while let row = try rows.next() {
            let how: Int = row[6]
            guard ways.indices.contains(how), let time = milliseconds(row[8]) else { continue }
            attempts.append(AttemptRow(puzzle: row[0], rating: row[1], deviation: row[2], solved: row[3], wrong: row[4], milliseconds: row[5],
                                       how: ways[how], day: row[7], stamp: Stamp(milliseconds: time, device: row[9])))
        }
        return attempts
    }

    private static func ratings(_ kind: EntryKind, _ db: Database) throws -> [RatingRow] {
        try Row.fetchAll(db, sql: "select rating, at, device from entry where kind = ? order by at, device", arguments: [kind.rawValue]).compactMap { row in
            milliseconds(row[1]).map { RatingRow(rating: row[0], stamp: Stamp(milliseconds: $0, device: row[2])) }
        }
    }

    // MARK: The table worked out from the day records

    /// `kind` in the table `entry`.
    private enum EntryKind: Int { case attempt = 1, start, rating }
    private static let ways = ["session", "daily", "again", "own"]
    /// Up to the year 5138, as sync has it.
    private static let times = 1..<100_000_000_000_000

    private static func milliseconds(_ seconds: Double) -> Int? {
        Int(exactly: (seconds * 1000).rounded()).flatMap { times.contains($0) ? $0 : nil }
    }

    static func rebuildDays(_ db: Database) throws {
        try db.execute(sql: "delete from entry")
        let bodies = try Data.fetchCursor(db, sql: "select body from record where kind = 2 and body is not null order by name")
        while let body = try bodies.next() {
            if let day = try? JSON(body) { try listDay(day, db) }
        }
    }

    /// Lists the entries of a day record. Call it whenever one is written or arrives, in the same transaction. An
    /// entry never changes and is never dropped, so those listed before can stay. One that can't be used is left out.
    static func listDay(_ record: JSON, _ db: Database) throws {
        guard let day = record["day"]?.string, case .object(let entries)? = record["e"] else { return }
        let insert = try db.cachedStatement(sql: """
            insert or replace into entry (id, kind, at, device, day, puzzle, rating, deviation, solved, wrong, ms, how)
            values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """)
        for (id, entry) in entries {
            guard let parts = entry.array, parts.count == 2, let stamp = Stamp(parts[1]), times.contains(stamp.milliseconds) else { continue }
            let value = parts[0], at = Double(stamp.milliseconds) / 1000
            switch value["t"]?.string {
            case "try":
                guard let puzzle = value["p"]?.string, !puzzle.isEmpty, let solved = value["ok"]?.bool,
                      let how = value["how"]?.string.flatMap(ways.firstIndex(of:)) else { continue }
                // Without a rating that can be true the attempt isn't rated, but it was made.
                let rating = value["r"]?.int.flatMap { (1...4000).contains($0) ? $0 : nil }
                let deviation = value["rd"]?.int.flatMap { (0...500).contains($0) ? $0 : nil }
                try insert.execute(arguments: [id, EntryKind.attempt.rawValue, at, stamp.device, day, puzzle, rating, deviation, solved,
                                               value["wrong"]?.string, max(value["ms"]?.int ?? 0, 0), how])
            case "start":
                guard let rating = value["r"]?.int else { continue }
                try insert.execute(arguments: [id, EntryKind.start.rawValue, at, stamp.device, day, nil, rating, nil, nil, nil, nil, nil])
            case "rating" where value["site"]?.string == "chess.com" && value["pool"]?.string == "rapid":
                guard let rating = value["r"], rating == .null || rating.int != nil else { continue }
                try insert.execute(arguments: [id, EntryKind.rating.rawValue, at, stamp.device, day, nil, rating.int, nil, nil, nil, nil, nil])
            default: continue
            }
        }
    }
}
