import ChessCore
import CryptoKit
import Foundation

/// The rules that turn chances into the computer's move (data reference, section 13).
enum MoveChoice {
    /// From 0 up to 1, from the game and its log alone. So both devices would draw the same move.
    static func number(id: String, log: String) -> Double {
        let bytes = SHA256.hash(data: Data("\(id) \(log)".utf8)).prefix(8)
        return Double(bytes.reduce(UInt64(0)) { $0 << 8 | UInt64($1) }) / 0x1p64
    }

    /// The next move of the chosen opening, as long as every move so far has followed it.
    static func book(_ game: Game, opening: [Move]) -> Move? {
        guard game.start == .start, game.moves.count < opening.count, opening.starts(with: game.moves) else { return nil }
        let next = opening[game.moves.count]
        return game.position.legalMoves().contains(next) ? next : nil
    }

    /// With five or more points of material ahead, a move that stalemates keeps a quarter of its chance, and one
    /// that repeats a position for the third time keeps none. If nothing is left, all stay as they were.
    static func farAhead(_ chances: [MoveChance], in game: Game) -> [MoveChance] {
        let lead = game.position.materialBalance * (game.position.sideToMove == .white ? 1 : -1)
        guard lead >= 5 else { return chances }
        let kept = chances.map { entry in
            var next = game
            try? next.play(entry.move)
            return switch next.outcome?.reason {
            case .stalemate: entry.chance / 4
            case .repetition: 0.0
            default: entry.chance
            }
        }
        let total = kept.reduce(0, +)
        guard total > 0 else { return chances }
        return zip(chances, kept).map { MoveChance(move: $0.move, chance: $1 / total) }
    }

    /// The moves in alphabetical order, each with its share of the total.
    static func draw(_ chances: [MoveChance], number: Double) -> Move? {
        let possible = chances.filter { $0.chance > 0 }.map { ($0.move.uci, $0) }.sorted { $0.0 < $1.0 }.map(\.1)
        var rest = number * possible.reduce(0) { $0 + $1.chance }
        for entry in possible {
            if rest < entry.chance { return entry.move }
            rest -= entry.chance
        }
        return possible.last?.move
    }
}
