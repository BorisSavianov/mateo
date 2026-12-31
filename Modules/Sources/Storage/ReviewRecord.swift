import ChessCore
import Foundation
import GRDB
import Synchronization

/// A score as a review stores it, from White's side: hundredths of a pawn, or a mate in so many moves,
/// negative if Black mates.
public enum StoredScore: Sendable, Equatable {
    case centipawns(Int), mate(Int)

    init?(_ json: JSON?) {
        if let score = json?.int {
            self = .centipawns(score)
        } else if let text = json?.string, text.hasPrefix("#"), let moves = Int(text.dropFirst()) {
            self = .mate(moves)
        } else {
            return nil
        }
    }

    var json: JSON {
        switch self {
        case .centipawns(let score): .int(score)
        case .mate(let moves): .string("#\(moves)")
        }
    }
}

/// The review inside a game record (data reference, section 3). Labels, reasons and accuracy aren't stored:
/// the app works them out from these figures.
public struct StoredReview: Sendable, Equatable {
    public struct Scores: Sendable, Equatable {
        public var best: StoredScore
        /// Nil where only one move is legal.
        public var second: StoredScore?

        public init(best: StoredScore, second: StoredScore?) {
            self.best = best
            self.second = second
        }
    }

    public struct Line: Sendable, Equatable {
        public var score: StoredScore
        public var moves: [Move]

        public init(score: StoredScore, moves: [Move]) {
            self.score = score
            self.moves = moves
        }
    }

    public struct Puzzle: Sendable, Equatable {
        /// The half-move that slipped, counted from 1 along the current line.
        public var at: Int
        public var win: Bool
        public var moves: [Move]

        public init(at: Int, win: Bool, moves: [Move]) {
            self.at = at
            self.win = win
            self.moves = moves
        }
    }

    /// The fingerprint of the log that was reviewed.
    public var moves: String
    public var engine = "stockfish-19"
    /// The start of the network's fingerprint.
    public var net = "1a298aa575a0"
    /// Positions searched in the first and second pass.
    public var size: [Int]
    public var maia = "maia3-23m-1"
    /// The ratings used for White's and Black's moves.
    public var level: [Int]
    /// One entry for each position done; nil where the game is over by rule.
    public var scores: [Scores?]
    /// The best line from each of those positions, empty where there is none.
    public var lines: [[Move]]
    /// For every move done, Maia-3's chance of it and of the best move, in thousandths.
    public var found: [[Int]]
    /// By half-move from 1: the second pass's lines at the key moments.
    public var key: [Int: [Line]]
    /// Nil until they have been looked for.
    public var puzzles: [Puzzle]?

    public init(moves: String, size: [Int], level: [Int], scores: [Scores?] = [], lines: [[Move]] = [], found: [[Int]] = [],
                key: [Int: [Line]] = [:], puzzles: [Puzzle]? = nil) {
        self.moves = moves
        self.size = size
        self.level = level
        self.scores = scores
        self.lines = lines
        self.found = found
        self.key = key
        self.puzzles = puzzles
    }

    public init?(_ json: JSON?) {
        guard let json, let moves = json["moves"]?.string, let size = json["size"]?.array?.compactMap(\.int),
              let level = json["level"]?.array?.compactMap(\.int), level.count == 2,
              let scores = json["scores"]?.array, let lines = json["lines"]?.array, let found = json["found"]?.array
        else { return nil }
        var key: [Int: [Line]] = [:]
        if case .object(let entries)? = json["key"] {
            for (halfMove, list) in entries {
                guard let halfMove = Int(halfMove) else { continue }
                key[halfMove] = (list.array ?? []).compactMap { entry in
                    StoredScore(entry["s"]).map { Line(score: $0, moves: Self.moves(entry["l"])) }
                }
            }
        }
        self.init(moves: moves, size: size, level: level,
                  scores: scores.map { entry in
                      let both = entry.array ?? []
                      return StoredScore(both.first).map { Scores(best: $0, second: both.count > 1 ? StoredScore(both[1]) : nil) }
                  },
                  lines: lines.map(Self.moves), found: found.map { $0.array?.compactMap(\.int) ?? [] }, key: key,
                  puzzles: json["puzzles"]?.array?.compactMap { entry in
                      guard let at = entry["at"]?.int, let win = entry["win"]?.bool else { return nil }
                      return Puzzle(at: at, win: win, moves: Self.moves(entry["moves"]))
                  })
        engine = json["engine"]?.string ?? ""
        net = json["net"]?.string ?? ""
        maia = json["maia"]?.string ?? ""
    }

    /// As it goes into the record. Keys of `older` that this app doesn't know stay, if it covered the same line.
    public func json(over older: JSON? = nil) -> JSON {
        var all: [String: JSON] = [:]
        if older?["moves"]?.string == moves, case .object(let kept)? = older { all = kept }
        all["moves"] = .string(moves)
        all["engine"] = .string(engine)
        all["net"] = .string(net)
        all["size"] = .array(size.map(JSON.int))
        all["maia"] = .string(maia)
        all["level"] = .array(level.map(JSON.int))
        all["scores"] = .array(scores.map { $0.map { .array([$0.best.json, $0.second?.json ?? .null]) } ?? .null })
        all["lines"] = .array(lines.map { $0.isEmpty ? .null : Self.json($0) })
        all["found"] = .array(found.map { .array($0.map(JSON.int)) })
        all["key"] = .object(Dictionary(uniqueKeysWithValues: key.map { halfMove, lines in
            (String(halfMove), JSON.array(lines.map { .object(["s": $0.score.json, "l": Self.json($0.moves)]) }))
        }))
        all["puzzles"] = puzzles.map { list in
            .array(list.map { .object(["at": .int($0.at), "win": .bool($0.win), "moves": Self.json($0.moves)]) })
        }
        return .object(all)
    }

    private static func moves(_ json: JSON?) -> [Move] {
        json?.string?.split(separator: " ").compactMap { Move(uci: String($0)) } ?? []
    }

    private static func json(_ moves: [Move]) -> JSON { .string(moves.map(\.uci).joined(separator: " ")) }
}

extension GameRecord {
    /// The fingerprint of the log, which a review keeps to say which line it covers.
    public var logFingerprint: String { JSON.string(log).fingerprint }
    public var review: StoredReview? { StoredReview(json["review"]) }

    /// The current line: what remains once takebacks are applied.
    public var currentMoves: [Move] { line.compactMap { Move(uci: String($0.move)) } }
}

/// The parts of the Games list that only the app can work out, because they need the Review module.
public struct ListFigures: Sendable, Equatable {
    public var accuracyWhite, accuracyBlack: Double?
    /// The small advantage graph: one byte for each position, White's chance from 0 to 100.
    public var graph: Data?
    public var opening: String?

    public init(accuracyWhite: Double? = nil, accuracyBlack: Double? = nil, graph: Data? = nil, opening: String? = nil) {
        self.accuracyWhite = accuracyWhite
        self.accuracyBlack = accuracyBlack
        self.graph = graph
        self.opening = opening
    }
}

extension GameDatabase {
    /// The app sets this when it starts, so that the lists can be filled, and rebuilt, with what Review works out.
    public static let listFigures = Mutex<(@Sendable (GameRecord) -> ListFigures)?>(nil)

    /// Stores a review in its game. Throws `outdated` if the game has gone on since it was begun.
    public func saveReview(_ review: StoredReview, of id: String) async throws {
        try await write { db, _ in
            guard var record = try Self.game(id, db), !record.isEmptied, record.logFingerprint == review.moves else {
                throw DatabaseProblem.outdated
            }
            record.set("review", review.json(over: record.json["review"]))
            try Self.save(record, db)
        }
    }

    public func listFigures(of id: String) async throws -> ListFigures {
        try await read { db in
            let row = try Row.fetchOne(db, sql: "select accuracyWhite, accuracyBlack, graph, opening from library where id = ?", arguments: [id])
            return ListFigures(accuracyWhite: row?["accuracyWhite"], accuracyBlack: row?["accuracyBlack"], graph: row?["graph"],
                               opening: row?["opening"])
        }
    }

    /// The latest of your games that have a review, newest first, each with the side you played. Deleted games, games
    /// with no side of yours and records that can't be read are left out.
    public func reviewedGames(limit: Int = 30) async throws -> [(record: GameRecord, side: Side)] {
        try await read { db in
            try String.fetchAll(db, sql: """
                select id from library where graph is not null and you is not null and deleted is null
                order by begun desc, rowid limit ?
                """, arguments: [limit]).compactMap { id in
                guard let record = try? Self.game(id, db), let side = try? Self.side(of: record, db) else { return nil }
                return (record, side)
            }
        }
    }

    /// What a game's review adds to the lists, once its line in them is written.
    static func list(reviewOf game: GameRecord, _ db: Database) throws {
        guard let review = game.review, review.moves == game.logFingerprint else { return }
        if let figures = listFigures.withLock({ $0 })?(game) {
            try db.execute(sql: "update library set accuracyWhite = ?, accuracyBlack = ?, graph = ?, opening = coalesce(?, opening) where id = ?",
                           arguments: [figures.accuracyWhite, figures.accuracyBlack, figures.graph, figures.opening, game.id])
        }
        // Puzzles from your own games are those of your side, while the game isn't deleted.
        guard let you = try side(of: game, db), !game.isDeleted, let puzzles = review.puzzles else { return }
        var position = game.start.flatMap { try? Position(fen: $0) } ?? .start
        var positions = [position]
        for move in game.currentMoves {
            guard position.legalMoves().contains(move) else { return }
            position = position.applying(move)
            positions.append(position)
        }
        for puzzle in puzzles where positions.indices.contains(puzzle.at - 1) && positions[puzzle.at - 1].sideToMove == you {
            try db.execute(sql: "insert or replace into own (id, game, at, win, fen, moves, begun) values (?, ?, ?, ?, ?, ?, ?)",
                           arguments: ["\(game.id):\(puzzle.at)", game.id, puzzle.at, puzzle.win, positions[puzzle.at - 1].fen,
                                       puzzle.moves.map(\.uci).joined(separator: " "), game.begun])
        }
    }

    // MARK: Your Chess.com rating

    /// The rating you entered last, or nil if you never did or have cleared it (data reference, section 4).
    public func chessComRating(pool: String = "rapid") async throws -> Int? {
        try await read { db in
            var latest: (at: Stamp, rating: Int?)?
            for body in try Data.fetchAll(db, sql: "select body from record where kind = 2 and body is not null") {
                guard case .object(let entries)? = (try? JSON(body))?["e"] else { continue }
                for entry in entries.values {
                    guard let pair = entry.array, pair.count == 2, pair[0]["t"]?.string == "rating", pair[0]["site"]?.string == "chess.com",
                          pair[0]["pool"]?.string == pool, let at = Stamp(pair[1]), latest.map({ $0.at < at }) ?? true else { continue }
                    latest = (at, pair[0]["r"]?.int)
                }
            }
            return latest?.rating
        }
    }

    /// Writes the rating into today's record of this device. Nil clears it.
    public func setChessComRating(_ rating: Int?, pool: String = "rapid") async throws {
        try await write { db, stamp in
            let day = Date(timeIntervalSince1970: Double(stamp.milliseconds) / 1000)
                .formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash))
            let name = "day-\(stamp.device)-\(day.replacingOccurrences(of: "-", with: ""))"
            var record: [String: JSON] = ["v": .int(1), "device": .string(stamp.device), "day": .string(day)]
            var entries: [String: JSON] = [:]
            if let body = try Data.fetchOne(db, sql: "select body from record where name = ?", arguments: [name]),
               case .object(let kept) = try JSON(body) {
                record = kept
                if case .object(let list)? = kept["e"] { entries = list }
            }
            let id = (0..<6).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max)) }.joined()
            entries[id] = .array([.object(["t": .string("rating"), "site": .string("chess.com"), "pool": .string(pool),
                                           "r": rating.map(JSON.int) ?? .null]), stamp.json])
            record["e"] = .object(entries)
            try Self.put(name, kind: 2, .object(record), db)
        }
    }
}
