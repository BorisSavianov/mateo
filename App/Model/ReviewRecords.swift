import ChessCore
import Foundation
import Review
import Storage

// Between a game record and the Review module, which may not know each other.

extension Score {
    init(_ stored: StoredScore) {
        self = switch stored {
        case .centipawns(let value): .centipawns(value)
        case .mate(let moves): .mate(moves)
        }
    }
}

extension StoredScore {
    init(_ score: Score) {
        self = switch score {
        case .centipawns(let value): .centipawns(value)
        case .mate(let moves): .mate(moves)
        }
    }
}

/// The line a review covers: the start, the moves of the current line, and every position they lead through.
struct ReviewedLine {
    let start: Position
    let moves: [Move]
    let positions: [Position]

    /// Up to the first move that can't be played, which only a damaged record has.
    init(_ record: GameRecord) {
        let start = record.start.flatMap { try? Position(fen: $0) } ?? .start
        var positions = [start], moves: [Move] = []
        for move in record.currentMoves {
            guard positions[positions.count - 1].legalMoves().contains(move) else { break }
            positions.append(positions[positions.count - 1].applying(move))
            moves.append(move)
        }
        self.start = start
        self.moves = moves
        self.positions = positions
    }

    /// The game after so many half-moves, with the last one played on it, so that a board can show it.
    func game(at place: Int) -> Game {
        guard place > 0, place <= moves.count else { return Game(start: start) }
        var game = Game(start: positions[place - 1])
        try? game.play(moves[place - 1])
        return game
    }
}

extension ReviewFigures {
    /// The figures kept in a record.
    init(_ review: StoredReview, of line: ReviewedLine) {
        self.init(
            scores: review.scores.map { $0.map { PositionScore(best: Score($0.best), second: $0.second.map { Score($0) }) } },
            lines: review.lines, found: review.found,
            key: review.key.mapValues { $0.map { ScoredLine(score: Score($0.score), moves: $0.moves) } },
            puzzles: review.puzzles?.compactMap { puzzle in
                guard line.positions.indices.contains(puzzle.at - 1) else { return nil }
                return Puzzle(at: puzzle.at, side: line.positions[puzzle.at - 1].sideToMove, win: puzzle.win, moves: puzzle.moves)
            })
    }

    /// As the record keeps them.
    func stored(of record: GameRecord, level: [Int]) -> StoredReview {
        let settings = ReviewSettings()
        return StoredReview(
            moves: record.logFingerprint, size: [settings.firstNodes, settings.secondNodes], level: level,
            scores: scores.map { $0.map { StoredReview.Scores(best: StoredScore($0.best), second: $0.second.map { StoredScore($0) }) } },
            lines: lines, found: found,
            key: key.mapValues { $0.map { StoredReview.Line(score: StoredScore($0.score), moves: $0.moves) } },
            puzzles: puzzles?.map { StoredReview.Puzzle(at: $0.at, win: $0.win, moves: $0.moves) })
    }
}

extension GameRecord {
    /// The stored review, if it covers the game as it is now and was made the way this app makes one. A review
    /// that another version of the engine began is started again.
    var reviewToGoOnWith: StoredReview? {
        let ours = StoredReview(moves: "", size: [], level: [])
        let settings = ReviewSettings()
        guard let review, review.moves == logFingerprint, review.engine == ours.engine, review.net == ours.net,
              review.maia == ours.maia, review.size == [settings.firstNodes, settings.secondNodes] else { return nil }
        return review
    }

    /// The game's result as PGN writes it, or nil while it has none.
    var result: String? {
        log.split(separator: " ").last?.split(separator: ":").count == 2
            ? log.split(separator: " ").last?.split(separator: ":").first.map(String.init) : nil
    }

    /// The name a file gave `side`, if it gave one.
    func name(of side: Side) -> String? { json[side == .white ? "white" : "black"]?["name"]?.string }
}

/// The ratings a review gives Maia-3 (data reference, section 3).
enum ReviewLevels {
    /// White's and Black's. `yours` is the Chess.com rapid rating you gave in Settings, or else
    /// the app's own estimate from your counted games, on the same scale.
    static func levels(of record: GameRecord, yours: Int?) -> [Int] {
        var tags: [String: String] = [:]
        for tag in record.json["pgn"]?["tags"]?.array ?? [] {
            if let pair = tag.array, pair.count == 2, let key = pair[0].string, let value = pair[1].string { tags[key] = value }
        }
        let site: Level.Site = (tags["Site"] ?? "").lowercased().contains("lichess") ? .lichess : .chessCom
        let blitz = Level.isBlitz(clock: record.clock, on: site)
        func player(_ side: Side) -> JSON? { record.json[side == .white ? "white" : "black"] }
        func fromFile(_ side: Side) -> Int? {
            player(side)?["rating"]?.int.map { site == .lichess ? Level.lichess($0, blitz: blitz) : Level.chessCom($0, blitz: blitz) }
        }
        func own(_ side: Side) -> Int? {
            if let setting = player(side)?["setting"]?.int { return setting }
            if player(side)?["engine"]?.string?.hasPrefix("stockfish") == true { return 2600 }
            return fromFile(side)
        }
        // The rating shown for the computer is on Chess.com's rapid scale.
        func shown(_ side: Side) -> Int? { player(side)?["label"]?.int.map { Level.chessCom($0, blitz: false) } }
        return [Side.white, .black].map { side in
            own(side) ?? yours.map { Level.chessCom($0, blitz: false) } ?? fromFile(side.opposite) ?? shown(side.opposite)
                ?? Level.unknown
        }
    }
}

extension ListFigures {
    /// What the Games list takes from a game's review.
    init(_ record: GameRecord, names: OpeningNames?) {
        self.init()
        guard let stored = record.review, stored.moves == record.logFingerprint else { return }
        let line = ReviewedLine(record), figures = ReviewFigures(stored, of: line)
        let input = figures.input(start: line.start, moves: line.moves)
        guard let review = try? GameReview(input, inOpeningList: { names?.contains($0) == true }) else { return }
        if figures.scores.count == line.moves.count + 1 {
            accuracyWhite = review.accuracy?.white
            accuracyBlack = review.accuracy?.black
        }
        let chances = figures.chances(in: line.positions)
        if !chances.isEmpty { graph = Data(chances.map { UInt8($0.rounded()) }) }
        // As the lists have it: the code, then the name.
        opening = names.flatMap { try? $0.name(of: line.game(through: line.moves.count)) }.map { "\($0.code) \($0.name)" }
    }
}

extension ReviewedLine {
    /// The whole game up to `place`, for what needs its history. It stops where the rules would end it.
    func game(through place: Int) -> Game {
        var game = Game(start: start)
        for move in moves.prefix(place) { try? game.play(move) }
        return game
    }
}
