import ChessCore

/// Something that can judge a position. The app hands a review Stockfish; a test hands it fixed figures.
public protocol ReviewEngine: Sendable {
    /// The best `count` moves of a position that has a legal move, best first, each with its score from White's
    /// side and the line that follows it, searched to `nodes` positions. The answer depends on nothing else.
    /// Cancelling the task ends the search, and it throws.
    func lines(of position: Position, count: Int, nodes: Int) async throws -> [ScoredLine]
}

/// Something that can say how likely a player of a rating is to make each move.
public protocol ReviewPlayers: Sendable {
    /// `positions` are the game's so far, the current one last.
    func chances(after positions: [Position], player: Int, opponent: Int) async throws -> [Move: Double]
}

public struct ReviewSettings: Sendable, Hashable {
    /// Positions searched in the first pass, and at each key moment.
    public var firstNodes = 300_000, secondNodes = 3_000_000
    /// How many positions are searched side by side.
    public var width = 4
    /// Half-moves of a line that are kept: the longer around a slip and at key moments.
    public var shortLine = 6, longLine = 12

    public init() {}
}

/// The figures of a review, as far as it has come (data reference, section 3). Each list only ever grows, in the
/// order of the game, so a review that stops can go on from here.
public struct ReviewFigures: Sendable, Hashable {
    /// The first pass: one entry for each position done, nil where the game is over by rule.
    public var scores: [PositionScore?]
    /// Its best line from each of those positions.
    public var lines: [[Move]]
    /// Maia-3's chance of each move played and of the best move, in thousandths.
    public var found: [[Int]]
    /// The second pass: by half-move from 1, up to three lines from the position before it.
    public var key: [Int: [ScoredLine]]
    /// Both sides' missed wins and saves. Nil until the review is finished.
    public var puzzles: [Puzzle]?

    public init(scores: [PositionScore?] = [], lines: [[Move]] = [], found: [[Int]] = [], key: [Int: [ScoredLine]] = [:],
                puzzles: [Puzzle]? = nil) {
        self.scores = scores
        self.lines = lines
        self.found = found
        self.key = key
        self.puzzles = puzzles
    }

    public func isComplete(moves: Int) -> Bool { scores.count == moves + 1 && puzzles != nil }

    /// White's winning chance at every position done, from the start on, for the graph.
    public func chances(in positions: [Position]) -> [Double] {
        zip(positions, scores).map { position, score in
            score?.best.winningChance(for: .white) ?? GameReview.chanceOfAFinishedGame(position)
        }
    }

    /// The moves both of whose positions are done, as labels need them.
    public func input(start: Position, moves: [Move]) -> ReviewInput {
        let done = max(0, min(scores.count - 1, found.count, moves.count))
        let none = scores.isEmpty
        return ReviewInput(start: start, moves: Array(moves.prefix(done)),
                           scores: none ? [nil] : Array(scores.prefix(done + 1)),
                           lines: none ? [[]] : Array(lines.prefix(done + 1)),
                           found: found.prefix(done).map { $0.first ?? 0 }, secondPass: key)
    }
}

/// A review's work: which positions are searched, in what order, and what is kept of the answers.
public struct ReviewRun: Sendable {
    private let start: Position
    private let moves: [Move]
    private let levels: [Int]
    private let settings: ReviewSettings
    private let engine: any ReviewEngine
    private let players: any ReviewPlayers
    private let inOpeningList: @Sendable (Position) -> Bool
    private let positions: [Position]

    public typealias Report = @Sendable (ReviewFigures) async -> Void

    /// `moves` are the game's current line, and `levels` the ratings used for White's and Black's moves.
    public init(start: Position, moves: [Move], levels: [Int], settings: ReviewSettings = ReviewSettings(),
                engine: any ReviewEngine, players: any ReviewPlayers,
                inOpeningList: @escaping @Sendable (Position) -> Bool = { _ in false }) {
        self.start = start
        self.moves = moves
        self.levels = levels
        self.settings = settings
        self.engine = engine
        self.players = players
        self.inOpeningList = inOpeningList
        positions = moves.reduce(into: [start]) { $0.append($0.last!.applying($1)) }
    }

    /// Goes on from `figures` to the end, and reports after everything it adds. Cancelling the task stops it;
    /// what was last reported stays good.
    public func finish(_ figures: ReviewFigures = ReviewFigures(), report: @escaping Report = { _ in }) async throws -> ReviewFigures {
        for (index, move) in moves.enumerated() where !positions[index].legalMoves().contains(move) {
            throw ReviewError.illegalMove(index + 1)
        }
        var figures = consistent(figures)
        try await firstPass(&figures, report)
        try await secondPass(&figures, report)
        try await findPuzzles(&figures, report)
        return figures
    }

    /// The part of stored figures that fits together.
    private func consistent(_ figures: ReviewFigures) -> ReviewFigures {
        var figures = figures
        var done = min(figures.scores.count, figures.lines.count, moves.count + 1)
        while figures.found.count < min(done, moves.count) { done -= 1 }
        if done < figures.scores.count { figures.puzzles = nil }
        figures.scores = Array(figures.scores.prefix(done))
        figures.lines = Array(figures.lines.prefix(done))
        figures.found = Array(figures.found.prefix(min(done, moves.count)))
        return figures
    }

    private func review(_ figures: ReviewFigures) throws -> GameReview {
        try GameReview(figures.input(start: start, moves: moves), inOpeningList: inOpeningList)
    }

    // MARK: The passes

    private func firstPass(_ figures: inout ReviewFigures, _ report: Report) async throws {
        guard figures.scores.count <= moves.count else { return }
        let indices = Array(figures.scores.count...moves.count)
        try await inOrder(indices) { index -> (PositionScore?, [Move]) in
            if index == moves.count, isOverByRule { return (nil, []) }
            let lines = try await engine.lines(of: positions[index], count: 2, nodes: settings.firstNodes)
            guard let best = lines.first else { return (nil, []) }
            let second = lines.count > 1 ? lines[1].score : nil
            return (PositionScore(best: best.score, second: second), Array(best.moves.prefix(settings.longLine)))
        } commit: { offset, result in
            let index = indices[offset]
            if index < moves.count { figures.found.append(try await chances(at: index, best: result.1.first)) }
            figures.scores.append(result.0)
            figures.lines.append(result.1)
            await report(figures)
        }
        // Now that every label is known, only the lines around a slip stay long.
        let slips: Set<MoveLabel> = [.inaccuracy, .mistake, .blunder, .missedWin]
        let long = try review(figures).moves.enumerated().reduce(into: Set<Int>()) { kept, move in
            if let label = move.element.label, slips.contains(label) { kept.formUnion([move.offset, move.offset + 1]) }
        }
        let trimmed = figures.lines.enumerated().map { long.contains($0.offset) ? $0.element : Array($0.element.prefix(settings.shortLine)) }
        if trimmed != figures.lines {
            figures.lines = trimmed
            await report(figures)
        }
    }

    private func secondPass(_ figures: inout ReviewFigures, _ report: Report) async throws {
        try Task.checkCancellation()
        let wanted = try review(figures).keyMoments.filter { figures.key[$0] == nil }
        try await inOrder(wanted) { halfMove in
            try await engine.lines(of: positions[halfMove - 1], count: 3, nodes: settings.secondNodes).map {
                ScoredLine(score: $0.score, moves: Array($0.moves.prefix(settings.longLine)))
            }
        } commit: { offset, lines in
            figures.key[wanted[offset]] = lines
            await report(figures)
        }
    }

    private func findPuzzles(_ figures: inout ReviewFigures, _ report: Report) async throws {
        try Task.checkCancellation()
        guard figures.puzzles == nil else { return }
        let done = figures
        var puzzles: [Puzzle] = []
        try await inOrder(review(figures).puzzles) { puzzle in
            try await extended(puzzle, with: done)
        } commit: { _, puzzle in
            puzzles.append(puzzle)
        }
        figures.puzzles = puzzles
        await report(figures)
    }

    /// The puzzle's line, move by move, for as long as one answer stands out, up to three of the solver's.
    private func extended(_ puzzle: Puzzle, with figures: ReviewFigures) async throws -> Puzzle {
        var puzzle = puzzle
        var position = positions[puzzle.at - 1].applying(puzzle.moves[0])
        while puzzle.moves.count < 5, !position.legalMoves().isEmpty {
            guard let reply = try await judged(position, figures).best else { break }
            position = position.applying(reply)
            guard !position.legalMoves().isEmpty else { break }
            let answer = try await judged(position, figures)
            guard let best = answer.best, let score = answer.score,
                  let longer = puzzle.extended(reply: reply, best: best, scores: score) else { break }
            puzzle = longer
            position = position.applying(best)
        }
        return puzzle
    }

    /// What is known of a position: from the game if it was in it, and otherwise from a search.
    private func judged(_ position: Position, _ figures: ReviewFigures) async throws -> (best: Move?, score: PositionScore?) {
        let wanted = Self.sameness(position)
        if let index = positions.indices.first(where: { Self.sameness(positions[$0]) == wanted }),
           let score = figures.scores[index], let best = figures.lines[index].first {
            return (best, score)
        }
        let lines = try await engine.lines(of: position, count: 2, nodes: settings.firstNodes)
        let score = lines.first.map { PositionScore(best: $0.score, second: lines.count > 1 ? lines[1].score : nil) }
        return (lines.first?.moves.first, score)
    }

    // MARK: Parts

    /// Pieces, side to move, castling and en passant: what makes two positions the same one.
    private static func sameness(_ position: Position) -> String {
        position.fen.split(separator: " ").prefix(4).joined(separator: " ")
    }

    private var isOverByRule: Bool {
        let last = positions[moves.count]
        if last.legalMoves().isEmpty || last.isDeadByMaterial || last.halfmoveClock >= 100 { return true }
        let same = Self.sameness(last)
        return positions.count { Self.sameness($0) == same } >= 3
    }

    private func chances(at index: Int, best: Move?) async throws -> [Int] {
        let side = positions[index].sideToMove
        let own = side == .white ? 0 : 1
        let chances = try await players.chances(after: Array(positions[...index]), player: levels[own], opponent: levels[1 - own])
        func thousandths(_ move: Move?) -> Int {
            Int(((move.flatMap { chances[$0] } ?? 0) * 1000 + 0.5).rounded(.down))
        }
        return [thousandths(moves[index]), thousandths(best)]
    }

    /// Does `work` for every item, `settings.width` at a time, and hands the answers to `commit` in the items' order.
    private func inOrder<Item: Sendable, Answer: Sendable>(_ items: [Item], work: @escaping @Sendable (Item) async throws -> Answer,
                                                          commit: (Int, Answer) async throws -> Void) async throws {
        try await withThrowingTaskGroup(of: (Int, Answer).self) { group in
            var next = 0, committed = 0, waiting: [Int: Answer] = [:]
            while next < min(items.count, max(1, settings.width)) {
                let index = next, item = items[next]
                group.addTask { (index, try await work(item)) }
                next += 1
            }
            while let (index, answer) = try await group.next() {
                waiting[index] = answer
                while let answer = waiting.removeValue(forKey: committed) {
                    try await commit(committed, answer)
                    committed += 1
                    try Task.checkCancellation()
                }
                if next < items.count {
                    let index = next, item = items[next]
                    group.addTask { (index, try await work(item)) }
                    next += 1
                }
            }
        }
    }
}

extension Score {
    /// From an engine's figure, which is for the side to move.
    public init(centipawns: Int, for side: Side) { self = .centipawns(side == .white ? centipawns : -centipawns) }

    /// From an engine's mate, counted in half-moves and negative if the side to move is being mated.
    public init(mateInHalfMoves plies: Int, for side: Side) {
        let moves = (plies > 0 ? plies + 1 : plies) / 2
        self = .mate(side == .white ? moves : -moves)
    }
}
