import ChessCore
import Foundation

extension SearchResult.Score {
    /// The winning chance of the side to move, from 0 to 100. Scores beyond ten pawns count as ten (data reference,
    /// section 1).
    public var winningChance: Double {
        switch self {
        case .centipawns(let score): 50 + 50 * (2 / (1 + exp(-0.00368208 * Double(min(max(score, -1000), 1000)))) - 1)
        case .mate(let halfMoves): halfMoves > 0 ? 100 : 0
        }
    }
}

/// When the computer accepts a draw (data reference, section 13).
enum DrawRule {
    static let nodes = 150_000

    /// `chance` is the computer's winning chance.
    static func accepts(chance: Double, pieces: Int, halfMoves: Int) -> Bool {
        guard halfMoves >= 20 else { return false }
        return chance <= 40 || pieces <= 12 && chance <= 53
    }
}

/// When the computer resigns, if it may: hopelessly behind at four of its turns in a row.
enum ResignRule {
    static let nodes = 150_000

    /// The side to move's last four turns, this one first, or none if it wasn't five points behind at each.
    static func positions(in game: Game) -> [Position] {
        guard game.outcome == nil, game.moves.count >= 6 else { return [] }
        var all = [game.start]
        for move in game.moves { all.append(all.last!.applying(move)) }
        let turns = [0, 2, 4, 6].map { all[game.moves.count - $0] }
        return turns.allSatisfy { $0.materialBalance * ($0.sideToMove == .white ? 1 : -1) <= -5 } ? turns : []
    }

    static func isHopeless(_ chance: Double) -> Bool { chance <= 3 }
}

public enum ResignCheck {
    /// Whether the side to move is far enough behind for the question. If not, no engine is needed.
    public static func isWorthAsking(_ game: Game) -> Bool { !ResignRule.positions(in: game).isEmpty }
}

extension Stockfish {
    /// The winning chance of the side to move, from 0 to 100, also where the game is over.
    public func winningChance(in position: Position, nodes: Int, priority: SearchPriority = .game) async throws -> Double {
        if position.legalMoves().isEmpty { return position.isCheck ? 0 : 50 }
        return try await search(position, nodes: nodes, priority: priority).score.winningChance
    }

    /// The best move and what follows it, or nothing if the game in this position is over.
    public func hintLine(in position: Position) async throws -> [Move] {
        guard !position.legalMoves().isEmpty else { return [] }
        let found = try await search(position, nodes: 300_000)
        guard let moves = found.lines.first?.moves, moves.first == found.best else { return [found.best] }
        return moves
    }

    /// Whether the computer, playing `side`, takes a draw.
    public func acceptsDraw(in game: Game, for side: Side) async throws -> Bool {
        let position = game.position
        // Nothing to look at if even a lost position wouldn't do.
        guard DrawRule.accepts(chance: 0, pieces: position.pieceCount, halfMoves: game.moves.count) else { return false }
        let chance = try await winningChance(in: position, nodes: DrawRule.nodes)
        return DrawRule.accepts(chance: position.sideToMove == side ? chance : 100 - chance, pieces: position.pieceCount,
                                halfMoves: game.moves.count)
    }

    /// Whether the side to move has nothing left to play for.
    public func resigns(in game: Game) async throws -> Bool {
        let turns = ResignRule.positions(in: game)
        for position in turns where !ResignRule.isHopeless(try await winningChance(in: position, nodes: ResignRule.nodes)) { return false }
        return !turns.isEmpty
    }

    /// Stockfish's own move at full strength: three million positions, or as many as fit into a twentieth of its
    /// remaining milliseconds.
    public func reply(in position: Position, remaining: Int?) async throws -> Move {
        try await search(position, nodes: 3_000_000, within: remaining.map { .milliseconds(max($0 / 20, 1)) }).best
    }
}
