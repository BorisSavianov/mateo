import ChessCore
import Foundation

/// An engine's score from White's side, as a review stores it (data reference, section 3).
public enum Score: Sendable, Hashable {
    /// Hundredths of a pawn.
    case centipawns(Int)
    /// A forced mate in this many moves: positive if White mates, negative if Black does.
    case mate(Int)

    /// The winning chance of `side`, from 0 to 100. Scores beyond ten pawns count as ten (section 1).
    public func winningChance(for side: Side) -> Double {
        let white: Double = switch self {
        case .centipawns(let score): 50 + 50 * (2 / (1 + exp(-0.00368208 * Double(min(max(score, -1000), 1000)))) - 1)
        case .mate(let moves): moves > 0 ? 100 : 0
        }
        return side == .white ? white : 100 - white
    }
}

/// The best and second-best score of one position. There is no second where only one move is legal.
public struct PositionScore: Sendable, Hashable {
    public var best: Score
    public var second: Score?

    public init(best: Score, second: Score? = nil) {
        self.best = best
        self.second = second
    }
}

/// One line of the second pass, with its score.
public struct ScoredLine: Sendable, Hashable {
    public var score: Score
    public var moves: [Move]

    public init(score: Score, moves: [Move]) {
        self.score = score
        self.moves = moves
    }
}
