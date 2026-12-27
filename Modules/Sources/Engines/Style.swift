import ChessCore
import Foundation

/// How the human-like opponent leans. The styles are mild: stronger ones cost strength and hardly changed the play.
public enum Style: String, Sendable, CaseIterable {
    case natural, aggressive, solid, tricky

    /// How much stronger the style plays than natural at the same setting, in rating points.
    var bonus: Int { self == .tricky ? 50 : 0 }
}

/// What each style likes (data reference, section 13). Measured in Phase 5.
enum StyleRules {
    /// The winning chance after a move, and after the most natural reply to it.
    typealias Gain = (now: Double, then: Double)
    /// How many positions Stockfish looks at for each of the two.
    static let nodes = 4_000

    /// The moves a player of this level would think of: at least 3%, and at least a tenth of the likeliest.
    static func plausible(_ chances: [MoveChance]) -> [Int] {
        let top = chances.map(\.chance).max() ?? 0
        return chances.indices.filter { chances[$0].chance >= 0.03 && chances[$0].chance >= 0.1 * top }
    }

    /// The chances in the aggressive or solid style. They no longer add up to 1.
    static func shifted(_ chances: [MoveChance], in position: Position, _ style: Style) -> [MoveChance] {
        guard style == .aggressive || style == .solid else { return chances }
        var result = chances
        for index in plausible(chances) {
            let entry = chances[index]
            result[index] = MoveChance(move: entry.move, chance: entry.chance * exp(points(entry.move, in: position, style)))
        }
        return result
    }

    /// The chances in the tricky style, from the gain of each plausible move.
    static func tricky(_ chances: [MoveChance], gains: [Int: Gain]) -> [MoveChance] {
        let best = gains.values.map(\.now).max() ?? 0
        var result = chances
        for (index, gain) in gains where gain.now >= best - 6 {
            let entry = chances[index]
            result[index] = MoveChance(move: entry.move, chance: entry.chance * exp(min(max((gain.then - gain.now) / 15, 0), 1)))
        }
        return result
    }

    /// How much a move is in this style.
    static func points(_ move: Move, in position: Position, _ style: Style) -> Double {
        let side = position.sideToMove, after = position.applying(move), trades = isEvenTrade(move, in: position)
        switch style {
        case .natural, .tricky: return 0
        case .aggressive:
            let pressure = attacks(around: side.opposite, in: after) - attacks(around: side.opposite, in: position)
            let queens = trades && position.piece(on: move.from)?.kind == .queen
            return (after.isCheck ? 1 : 0) + limited(pressure) - (queens ? 1 : trades ? 0.5 : 0)
        case .solid:
            let relief = attacks(around: side, in: position) - attacks(around: side, in: after)
            let king = position.rookMove(castling: move) != nil ? 1.5 : 0.7 * Double(cover(of: side, in: after) - cover(of: side, in: position))
            return (trades ? 1 : 0) + king + limited(relief)
        }
    }

    private static func limited(_ attacks: Int) -> Double { min(max(Double(attacks) / 3, -1), 1) }

    /// How many times the other side attacks this king's square and the squares next to it.
    private static func attacks(around side: Side, in position: Position) -> Int {
        let king = position.kingSquare(of: side)
        return Square.all.filter { abs($0.file - king.file) <= 1 && abs($0.rank - king.rank) <= 1 }
            .reduce(0) { $0 + position.attackCount(on: $1, by: side.opposite) }
    }

    /// Of the king's file and the files beside it, how many have an own pawn one or two squares in front of the king.
    private static func cover(of side: Side, in position: Position) -> Int {
        let king = position.kingSquare(of: side), forward = side == .white ? 1 : -1
        guard (side == .white ? king.rank : 7 - king.rank) <= 1 else { return 0 }
        return (max(king.file - 1, 0)...min(king.file + 1, 7)).count { file in
            [1, 2].contains { position.piece(on: Square(file: file, rank: king.rank + forward * $0)) == Piece(side: side, kind: .pawn) }
        }
    }

    /// Taking a protected piece, not a pawn, with a piece of the same value.
    static func isEvenTrade(_ move: Move, in position: Position) -> Bool {
        guard let taken = position.piece(on: move.to), taken.kind != .pawn,
              position.piece(on: move.from)?.kind.value == taken.kind.value else { return false }
        return position.attackCount(on: move.to, by: taken.side) > 0
    }
}
