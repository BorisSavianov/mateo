import ChessCore
import Foundation
import GRDB

/// A name from an imported file, to ask whether it's you.
public struct ImportedName: Sendable, Equatable, Identifiable {
    public let name: String
    public let games: Int
    public let sites: [GameSite]
    public var id: String { name.lowercased() }
}

/// What came of an import.
public struct ImportSummary: Sendable, Equatable {
    /// How many games the file holds, as far as it was read.
    public var found = 0
    public var added = 0
    /// Games you had deleted.
    public var restored = 0
    /// Games you had, now with more moves.
    public var longer = 0
    public var known = 0
    /// What couldn't be read.
    public var problems: [PGNProblem] = []
    /// The places in the file of games too large to keep.
    public var tooLarge: [Int] = []
    /// The names to choose yourself from. Empty if one of them is already known to be you, or nothing was added.
    public var players: [ImportedName] = []
    public var stopped = false

    public init() {}
}

extension GameDatabase {
    /// Apple's limit for one record is 1 MB (data reference, section 18).
    static let recordLimit = 700_000
    /// Kept free for a review.
    private static let reviewBytes = 100

    /// Adds the games of a PGN file. Cancel the task to stop: what was added until then stays.
    @concurrent
    public func importGames(_ data: Data, progress: @Sendable (Double) -> Void = { _ in }) async throws -> ImportSummary {
        var reader = try PGNReader(data)
        var summary = ImportSummary(), names = Names()
        do {
            while !Task.isCancelled {
                var batch: [(number: Int, entry: PGNEntry)] = []
                while batch.count < 100, let entry = reader.next() { batch.append((reader.found, entry)) }
                if batch.isEmpty { break }
                let entries = batch, before = summary, seen = names
                (summary, names) = try await write { db, stamp in try Self.add(entries, to: before, seen, db, stamp) }
                progress(reader.progress)
            }
        } catch {
            guard Task.isCancelled else { throw error }
        }
        summary.stopped = Task.isCancelled && reader.progress < 1
        summary.found = reader.found
        if !names.known { summary.players = names.mostCommon }
        return summary
    }

    /// The names in the games that were added.
    private struct Names: Sendable {
        var known = false
        private var all: [String: (name: String, games: Int, sites: Set<GameSite>)] = [:]

        mutating func count(_ name: String, on site: GameSite) {
            var entry = all[name.lowercased()] ?? (name, 0, [])
            entry.games += 1
            entry.sites.insert(site)
            all[name.lowercased()] = entry
        }

        var mostCommon: [ImportedName] {
            all.values.sorted { ($1.games, $0.name.lowercased()) < ($0.games, $1.name.lowercased()) }.prefix(4)
                .map { ImportedName(name: $0.name, games: $0.games, sites: $0.sites.sorted { $0.rawValue < $1.rawValue }) }
        }
    }

    private static func add(_ entries: [(number: Int, entry: PGNEntry)], to summary: ImportSummary, _ names: Names,
                            _ db: Database, _ stamp: Stamp) throws -> (ImportSummary, Names) {
        var summary = summary, names = names
        let mine = try yourNames(db)
        for (number, entry) in entries {
            guard case .game(let game) = entry else {
                if case .skipped(let problem) = entry { summary.problems.append(problem) }
                continue
            }
            let record = GameRecord(imported: game, stamp: stamp)
            let row = try Row.fetchOne(db, sql: "select body, held from record where name = ?", arguments: ["game-" + record.id])
            var old: GameRecord?
            if let row {
                // A version this app can't read is left as it is.
                guard row["held"] == nil, let body: Data = row["body"], let found = try? GameRecord(body),
                      found.json["v"]?.int ?? .max <= GameRecord.format else {
                    summary.known += 1
                    continue
                }
                if !found.isEmptied { old = found }
            }
            if let old {
                let merged = old.imported(again: record, stamp)
                let isLonger = merged.log != old.log
                if isLonger, !fits(merged) {
                    summary.tooLarge.append(number)
                    continue
                }
                try save(merged, db, gone: .some(nil))
                if old.isDeleted { summary.restored += 1 } else if isLonger { summary.longer += 1 } else { summary.known += 1 }
                continue
            }
            guard fits(record) else {
                summary.tooLarge.append(number)
                continue
            }
            try save(record, db, gone: .some(nil))
            summary.added += 1
            let site = GameSite(record)
            for name in [game.white, game.black].compactMap({ $0 }) {
                if mine.contains("\(site.rawValue):\(name.lowercased())") { names.known = true }
                names.count(name, on: site)
            }
        }
        return (summary, names)
    }

    private static func fits(_ record: GameRecord) -> Bool {
        record.json.data.count + reviewBytes * record.halfMoves <= recordLimit
    }
}

extension GameRecord {
    /// A game from a file (data reference, section 17).
    init(imported game: PGNGame, stamp: Stamp) {
        func player(_ name: String?, _ rating: Int?) -> JSON {
            var entry: [String: JSON] = ["name": .string(name ?? "?")]
            if let rating { entry["rating"] = .int(rating) }
            return .object(entry)
        }
        var events = game.moves.map(\.move.uci)
        var left = game.moves.map { $0.clock.map(JSON.int) ?? .null }
        if let outcome = game.outcome {
            events.append(Self.ending(outcome))
            left.append(.null)
        }
        var pgn: [String: JSON] = ["tags": .array(game.tags.map { .array([.string($0.name), .string($0.value)]) })]
        pgn["text"] = game.text.map(JSON.string)

        var all: [String: JSON] = [:]
        all["v"] = .int(Self.format)
        all["id"] = .string(game.recordID)
        all["of"] = .null
        all["kind"] = .string(Kind.imported.rawValue)
        all["begun"] = game.begun.map(JSON.string) ?? .null
        all["start"] = game.start.map { .string($0.fen) } ?? .null
        all["white"] = player(game.white, game.whiteRating)
        all["black"] = player(game.black, game.blackRating)
        all["clock"] = game.timeControl.map(JSON.string) ?? .null
        all["log"] = .string(events.joined(separator: " "))
        all["left"] = .array(left)
        all["now"] = .null
        all["aids"] = .array([])
        all["played"] = stamp.json
        all["pgn"] = .object(pgn)
        all["notes"] = .object([:])
        all["del"] = Self.notDeleted(stamp)
        self = try! GameRecord(.object(all))
    }

    private static func notDeleted(_ stamp: Stamp) -> JSON { .object(["on": .bool(false), "at": stamp.json, "seen": .null]) }

    /// This game after importing it once more. Every import takes back a deletion; the moves change only if
    /// the file's line goes further than this one, which has no result yet.
    func imported(again file: GameRecord, _ stamp: Stamp) -> GameRecord {
        var merged = self
        merged.set("del", Self.notDeleted(stamp))
        let mine = line.map(\.move), theirs = file.line.map(\.move)
        guard end == nil, theirs.starts(with: mine), theirs.count > mine.count || file.end != nil else { return merged }
        // Only what goes beyond this log is added, so that takebacks stay.
        let added = file.events.dropFirst(mine.count)
        merged.set("log", .string((events + added).joined(separator: " ")))
        merged.set("left", .array((left + file.left.dropFirst(mine.count)).map { $0.map(JSON.int) ?? .null }))
        merged.set("played", stamp.json)
        merged.set("pgn", file.json["pgn"] ?? .null)
        return merged
    }

    /// A position, its moves and the lines beside them from the analysis board. Without a move there's nothing to keep.
    public static func fromBoard(id: String = newID(), begun: Date, zone: TimeZone = .current, start: Position?, moves: [Move],
                                 lines: [[Move]] = [], white: String? = nil, black: String? = nil, result: GameResult? = nil) -> GameRecord {
        var game = Game(start: start ?? .start)
        for move in moves where (try? game.play(move)) == nil { break }
        var outcome: Outcome?
        if let judged = game.outcome, game.moves.count == moves.count, result == nil || result == judged.result {
            outcome = judged
        } else if let result {
            outcome = Outcome(result, result == .draw ? .agreement : .other)
        }
        var events = moves.map(\.uci)
        if let outcome, !moves.isEmpty { events.append(ending(outcome)) }

        func player(_ name: String?) -> JSON {
            let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return .object(["name": .string(name.isEmpty ? "?" : String(name.prefix(100)))])
        }
        let never = Stamp.never
        var all: [String: JSON] = [:]
        all["v"] = .int(format)
        all["id"] = .string(id)
        all["of"] = .null
        all["kind"] = .string(Kind.board.rawValue)
        all["begun"] = .string(begun.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: zone)))
        all["start"] = start.flatMap { $0 == .start ? nil : .string($0.fen) } ?? .null
        all["white"] = player(white)
        all["black"] = player(black)
        all["clock"] = .null
        all["log"] = .string(events.joined(separator: " "))
        all["left"] = .array(events.map { _ in .null })
        all["now"] = .null
        all["aids"] = .array([])
        all["played"] = never.json
        all["notes"] = Variations.notes(of: lines, beside: moves)
        all["del"] = notDeleted(never)
        return try! GameRecord(.object(all))
    }
}

extension GameDatabase {
    /// Keeps a game from the analysis board, if it has a move.
    public func add(_ record: GameRecord) async throws {
        guard !record.events.isEmpty else { return }
        try await write { db, stamp in
            var record = record
            record.set("played", stamp.json)
            // iCloud takes no larger record.
            guard record.json.data.count <= Self.recordLimit else { throw DatabaseProblem.other("This game has too many lines.") }
            try Self.save(record, db, gone: .some(nil))
        }
    }
}
