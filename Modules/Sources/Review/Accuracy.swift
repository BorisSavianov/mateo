import ChessCore
import Foundation

/// The accuracy of both players, from 0 to 100, by Lichess's method in the five steps of section 14.
public struct Accuracy: Sendable, Hashable {
    public var white: Double
    public var black: Double

    /// `chances` are White's winning chances in every position, `losses` what each move gave away, and `first`
    /// is the side that made the first one. Both sides need a move; whether there are enough is the caller's matter.
    init(chances: [Double], losses: [Double], first: Side) {
        // 1. Each move's score.
        let scores = losses.map { loss in
            loss == 0 ? 100 : min(max(103.1668 * exp(-0.04354 * loss) - 3.1669 + 1, 0), 100)
        }
        // 2. The starting position counts as +15 hundredths of a pawn.
        var chances = chances
        chances[0] = Score.centipawns(15).winningChance(for: .white)
        // 3 and 4. A move weighs as much as the chances swung in the window that ends after it.
        let width = min(max(losses.count / 10, 2), 8)
        let weights = losses.indices.map { index in
            let start = max(index + 2 - width, 0)
            let window = chances[start..<start + width]
            let mean = window.reduce(0, +) / Double(width)
            let variance = window.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(width)
            return min(max(variance.squareRoot(), 0.5), 12)
        }
        // 5. Halfway between the weighted and the harmonic mean of the player's moves.
        func accuracy(of side: Side) -> Double {
            let mine = losses.indices.filter { $0.isMultiple(of: 2) == (side == first) }
            let weighted = mine.reduce(0) { $0 + scores[$1] * weights[$1] } / mine.reduce(0) { $0 + weights[$1] }
            let harmonic = Double(mine.count) / mine.reduce(0) { $0 + 1 / max(scores[$1], 1) }
            return (weighted + harmonic) / 2
        }
        white = accuracy(of: .white)
        black = accuracy(of: .black)
    }
}
