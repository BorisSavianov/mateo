import ChessCore
import Foundation
import GRDB

/// A website a game can be from. Your name on one needn't be yours on another.
public enum GameSite: String, Sendable, CaseIterable {
    case chessCom = "chess.com", lichess = "lichess.org", other

    init(_ game: GameRecord) {
        let places = [game.tag("Site"), game.tag("Link")].compactMap { $0?.lowercased() }
        self = [.chessCom, .lichess].first { site in places.contains { $0.contains(site.rawValue) } } ?? .other
    }
}

/// A line in Games or in Recently Deleted.
public struct LibraryGame: Sendable, Equatable, Identifiable {
    public let id: String
    /// The first version's ID, if this is a second one.
    public let of: String?
    public let kind: GameRecord.Kind?
    /// Local date and time, or as much of it as is known.
    public let begun: String?
    public let white: String
    public let black: String
    public let you: Side?
    public let result: GameResult?
    public let reason: EndReason?
    public let halfMoves: Int
    public let openingCode: String?
    public let opening: String?
    /// The computer's rating, in a game against it.
    public let label: Int?
    /// How many days are left before it's gone, in Recently Deleted.
    public let daysLeft: Int?

    init(_ row: Row, now: Date? = nil) {
        id = row["id"]
        of = row["of"]
        kind = (row["kind"] as Int?).flatMap { GameDatabase.kinds.indices.contains($0) ? GameDatabase.kinds[$0] : nil }
        begun = row["begun"]
        white = row["white"]
        black = row["black"]
        you = (row["you"] as Int?).map { $0 == 0 ? .white : .black }
        result = (row["result"] as Int?).flatMap { GameRecord.endResults.indices.contains($0) ? GameRecord.endResults[$0] : nil }
        reason = (row["how"] as Int?).flatMap { GameRecord.endReasons.indices.contains($0) ? GameRecord.endReasons[$0] : nil }
        halfMoves = row["moves"]
        label = row["label"]
        // Kept as the code, a space and the name, or empty if the moves have no name.
        let named = (row["opening"] as String?).flatMap { $0.isEmpty ? nil : $0 }
        openingCode = named.map { String($0.prefix(3)) }
        opening = named.map { String($0.dropFirst(4)) }
        daysLeft = now.map { now in
            let gone: Double = row["gone"] ?? row["deleted"] ?? now.timeIntervalSince1970
            return max(0, GameDatabase.keptDays - Int(max(0, now.timeIntervalSince1970 - gone) / 86_400))
        }
    }
}

/// What to show of the games.
public struct LibraryFilter: Sendable, Equatable {
    public enum Result: Sendable, CaseIterable { case won, lost, drawn }
    /// Words that must all be there, each from its start.
    public var words: String
    /// From your side.
    public var result: Result?
    /// A year or a month, such as `2026` or `2026-11`.
    public var period: String?
    /// An opening's name up to its first colon.
    public var opening: String?

    public init(words: String = "", result: Result? = nil, period: String? = nil, opening: String? = nil) {
        self.words = words
        self.result = result
        self.period = period
        self.opening = opening
    }
}

extension GameDatabase {
    /// How long a deleted game can be brought back (D-033).
    static let keptDays = 30

    private static let columns = ["id", "of", "kind", "begun", "white", "black", "you", "result", "how", "moves", "opening", "deleted", "label"]
        .map { "library." + $0 }.joined(separator: ", ")

    // MARK: Lists

    /// Finished and imported games, the latest first. Games without a date come last.
    public func library(_ filter: LibraryFilter = .init(), from offset: Int = 0, limit: Int = 200) async throws -> [LibraryGame] {
        try await read { db in
            let (terms, arguments) = Self.query(filter)
            return try Row.fetchAll(db, sql: "select \(Self.columns) from library where \(terms) order by begun desc, library.rowid limit ? offset ?",
                                    arguments: arguments + [limit, offset]).map { LibraryGame($0) }
        }
    }

    /// The line of one game, or nil.
    public func libraryGame(_ id: String) async throws -> LibraryGame? {
        try await read { try Row.fetchOne($0, sql: "select \(Self.columns) from library where id = ?", arguments: [id]).map { LibraryGame($0) } }
    }

    public func libraryCount(_ filter: LibraryFilter = .init()) async throws -> Int {
        try await read { db in
            let (terms, arguments) = Self.query(filter)
            return try Int.fetchOne(db, sql: "select count(*) from library where \(terms)", arguments: arguments) ?? 0
        }
    }

    private static let youWon = "((result = 0 and you = 0) or (result = 1 and you = 1))"

    private static func query(_ filter: LibraryFilter) -> (String, StatementArguments) {
        var terms = ["finished = 1", "deleted is null"]
        var arguments: StatementArguments = []
        var words = filter.words.lowercased().split { !$0.isLetter && !$0.isNumber }.prefix(10).map(String.init)
        // A loss by White is also "Black won", so "won" asks for the result, not for the word.
        while let index = words.firstIndex(of: "won") {
            if index > 0, let side = ["white", "black"].firstIndex(of: words[index - 1]) {
                terms.append("result = \(side)")
                words.removeSubrange(index - 1...index)
            } else {
                terms.append(youWon)
                words.remove(at: index)
            }
        }
        if !words.isEmpty {
            terms.append("library.rowid in (select rowid from search where search match ?)")
            arguments += [words.map { "\"\($0)\"*" }.joined(separator: " ")]
        }
        switch filter.result {
        case .won: terms.append(youWon)
        case .lost: terms.append("((result = 1 and you = 0) or (result = 0 and you = 1))")
        case .drawn: terms.append("result = 2")
        case nil: break
        }
        if let period = filter.period {
            terms.append("begun >= ? and begun < ?")
            arguments += [period, period + "~"]
        }
        if let opening = filter.opening {
            terms.append("(substr(opening, 5) = ? or (substr(opening, 5) >= ? and substr(opening, 5) < ?))")
            arguments += [opening, opening + ":", opening + ";"]
        }
        return (terms.joined(separator: " and "), arguments)
    }

    /// What search looks through (data reference, section 6).
    static func words(of game: GameRecord, white: String, black: String, result: Int?, you: Side?, opening: String?) -> String {
        var words = [white, black, opening, game.tag("Event"), game.tag("Site")].compactMap { $0 }
        if let result {
            words.append(["White won", "Black won", "draw"][result])
            if let you { words.append(result == 2 ? "drew" : (result == 0) == (you == .white) ? "won" : "lost") }
        }
        return words.joined(separator: " ")
    }

    /// The months that have games, the latest first, such as `2026-11`.
    public func months() async throws -> [String] {
        try await read {
            try String.fetchAll($0, sql: """
                select distinct substr(begun, 1, 7) from library where finished = 1 and deleted is null and begun is not null order by 1 desc
                """)
        }
    }

    /// The openings your games began with, by their names up to the first colon.
    public func openingFamilies() async throws -> [String] {
        try await read {
            try String.fetchAll($0, sql: """
                select distinct case when instr(substr(opening, 5), ':') > 0
                    then substr(opening, 5, instr(substr(opening, 5), ':') - 1) else substr(opening, 5) end
                from library where finished = 1 and deleted is null and opening <> '' order by 1
                """)
        }
    }

    /// Fills in the opening names that the lists don't have yet. It can be stopped, and goes on the next time.
    public func nameOpenings(_ names: OpeningNames) async throws {
        while true {
            try Task.checkCancellation()
            let bodies = try await read {
                try Row.fetchAll($0, sql: """
                    select library.id as id, body from library join record on record.name = 'game-' || library.id
                    where finished = 1 and opening is null limit 500
                    """).map { ($0["id"] as String, $0["body"] as Data?) }
            }
            if bodies.isEmpty { return }
            let found = bodies.map { id, body in
                (id, (body.flatMap { try? GameRecord($0) }).flatMap { try? Self.opening(of: $0, names) })
            }
            try await pool.write { db in
                for (id, opening) in found {
                    try db.execute(sql: "update library set opening = ? where id = ? and opening is null", arguments: [opening ?? "", id])
                    if db.changesCount > 0, let opening {
                        try db.execute(sql: "update search set words = words || ' ' || ? where rowid = (select rowid from library where id = ?)",
                                       arguments: [opening, id])
                    }
                }
            }
        }
    }

    private static func opening(of game: GameRecord, _ names: OpeningNames) throws -> String? {
        guard game.start == nil else { return nil }
        let moves = game.line.prefix(OpeningNames.longest).compactMap { Move(uci: String($0.move)) }
        return try names.name(after: moves).map { "\($0.code) \($0.name)" }
    }

    /// Games that a newer version of the app has changed beyond what this one can read.
    public func gamesNeedingNewerApp() async throws -> Int {
        try await read { try Int.fetchOne($0, sql: "select count(*) from record where kind = 1 and held is not null") ?? 0 }
    }

    // MARK: Recently Deleted

    /// Deleted games, unfinished ones too, the latest deletion first.
    public func recentlyDeleted() async throws -> [LibraryGame] {
        let now = clock()
        return try await read {
            try Row.fetchAll($0, sql: """
                select \(Self.columns), gone from library join record on record.name = 'game-' || library.id
                where deleted is not null order by deleted desc
                """).map { LibraryGame($0, now: now) }
        }
    }

    /// Leaves only a trace of games deleted more than thirty days ago (data reference, section 9). With syncing
    /// on, a deletion that iCloud doesn't have yet waits.
    @discardableResult
    public func emptyExpired(syncing: Bool) async throws -> Int {
        let before = clock().timeIntervalSince1970 - Double(Self.keptDays) * 86_400
        return try await write { db, _ in
            let bodies = try Data.fetchAll(db, sql: """
                select body from record where gone is not null and gone < ? and kind = 1 and held is null and body is not null
                """ + (syncing ? " and unsent = 0" : ""), arguments: [before])
            var count = 0
            for body in bodies {
                guard let old = try? GameRecord(body), old.isDeleted, !old.isEmptied else { continue }
                var trace: [String: JSON] = ["id": .string(old.id), "gone": .bool(true)]
                for key in ["v", "of", "del"] { trace[key] = old.json[key] }
                try Self.save(try GameRecord(.object(trace)), db)
                count += 1
            }
            return count
        }
    }

    // MARK: Which side was you

    /// Chooses your side in one game, or neither.
    public func setSide(_ id: String, _ side: Side?) async throws {
        try await write { db, stamp in
            guard var record = try Self.game(id, db), !record.isEmptied else { return }
            var notes: [String: JSON] = [:]
            if case .object(let kept)? = record.json["notes"] { notes = kept }
            notes["you"] = .array([.string(side.map { $0 == .white ? "w" : "b" } ?? "-"), stamp.json])
            record.set("notes", .object(notes))
            try Self.save(record, db)
        }
    }

    /// Says whether a name in imported games is yours, and works out your side again in the games that have it.
    /// Says whether a name is yours, and lists the imported games under it again.
    public func setName(_ name: String, on sites: [GameSite], isYou: Bool) async throws {
        let ids = try await write { db, stamp -> [String] in
            guard case .object(var all) = try Self.settings(db) else { return [] }
            var entries: [String: JSON] = [:]
            if case .object(let kept)? = all["e"] { entries = kept }
            for site in sites { entries["name:\(site.rawValue):\(name)"] = .array([.bool(isYou), stamp.json]) }
            all["e"] = .object(entries)
            try Self.put("settings", kind: 3, .object(all), db)

            let lowered = name.lowercased()
            let games = try Row.fetchAll(db, sql: "select id, white, black from library where kind = ?",
                                         arguments: [Self.kinds.firstIndex(of: .imported)])
            return games.filter { ($0["white"] as String).lowercased() == lowered || ($0["black"] as String).lowercased() == lowered }
                .map { $0["id"] }
        }
        // In groups, so that a move of a game you're playing doesn't wait for thousands of games.
        for first in stride(from: 0, to: ids.count, by: 100) {
            let group = Array(ids[first..<min(first + 100, ids.count)])
            try await write { db, _ in
                for id in group { if let record = try Self.game(id, db) { try Self.list(record, db) } }
            }
        }
    }

    /// The names that are yours, as `site:name` in small letters. Of two spellings, the later answer counts.
    static func yourNames(_ db: Database) throws -> Set<String> {
        guard case .object(let entries)? = try settings(db)["e"] else { return [] }
        var latest: [String: (Stamp, Bool)] = [:]
        for (key, entry) in entries where key.hasPrefix("name:") {
            guard let parts = entry.array, parts.count == 2, let isYou = parts[0].bool, let stamp = Stamp(parts[1]) else { continue }
            let name = String(key.dropFirst(5)).lowercased()
            if latest[name].map({ $0.0 < stamp }) ?? true { latest[name] = (stamp, isYou) }
        }
        return Set(latest.filter(\.value.1).keys)
    }

    /// Your side as you chose it, or for an imported game without a choice, by the names that are yours.
    static func side(of game: GameRecord, _ db: Database) throws -> Side? {
        if game.json["notes"]?["you"] != nil { return game.you }
        guard game.kind == .imported else { return nil }
        let mine = try yourNames(db), site = GameSite(game).rawValue
        func isMine(_ side: String) -> Bool {
            game.json[side]?["name"]?.string.map { mine.contains("\(site):\($0.lowercased())") } ?? false
        }
        let white = isMine("white"), black = isMine("black")
        return white == black ? nil : white ? .white : .black
    }
}

extension GameRecord {
    /// A tag of the file the game was imported from.
    public func tag(_ name: String) -> String? {
        json["pgn"]?["tags"]?.array?.first { $0.array?.first?.string == name }?.array?.last?.string
    }
}
