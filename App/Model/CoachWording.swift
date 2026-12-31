import BoardUI
import ChessCore
import Foundation
import Review

/// The words that teach: the idea behind a hint, and what a move you tried was.
enum CoachWording {
    static func idea(_ idea: Idea) -> String {
        switch idea {
        case .mate(let moves): String(localized: "There's a mate in \(moves).")
        case .pattern(let pattern): Self.idea(pattern)
        case .wins(let kind): String(localized: "You can win a \(BoardWording.name(kind)).")
        case .saves(let kind): String(localized: "Your \(BoardWording.name(kind)) is in danger.")
        case .check: String(localized: "Look for a check.")
        case .quiet: String(localized: "It's a quiet move: nothing is won by force.")
        }
    }

    private static func idea(_ pattern: Reason.Pattern) -> String {
        switch pattern {
        case .promotion: String(localized: "A pawn can get through.")
        case .leftUnprotected: String(localized: "Something of theirs isn't protected.")
        case .cheaperPiece: String(localized: "You can win a piece with a cheaper one.")
        case .attackedMore: String(localized: "Something of theirs is attacked more than it's protected.")
        case .pinnedProtector: String(localized: "One of their protectors can't really move.")
        case .doubleCheck: String(localized: "Look for a double check.")
        case .fork: String(localized: "Look for a fork.")
        case .discoveredCheck: String(localized: "Look for a discovered check.")
        case .discoveredAttack: String(localized: "Look for a discovered attack.")
        case .skewer: String(localized: "Look for a skewer.")
        case .protectorRemoved: String(localized: "Look at what protects their pieces.")
        case .pin: String(localized: "Look for a pin.")
        case .trappedPiece: String(localized: "One of their pieces is short of squares.")
        case .checkWinsTime: String(localized: "A check can win you time.")
        case .twoThreats: String(localized: "Look for a move with two threats.")
        }
    }

    /// `Nf3 is a good move`, from the position before the move.
    static func title(_ tried: TriedMove, before position: Position) -> String {
        let move = position.san(for: tried.move)
        return switch tried.name {
        case .brilliant: String(localized: "\(move) is brilliant")
        case .strong: String(localized: "\(move) is a strong move")
        case .best: String(localized: "\(move) is the best move")
        case .good: String(localized: "\(move) is a good move")
        case .inaccuracy: String(localized: "\(move) is an inaccuracy")
        case .mistake: String(localized: "\(move) is a mistake")
        case .blunder: String(localized: "\(move) is a blunder")
        }
    }

    /// How it stands against the move that was played in the game.
    static func comparison(_ tried: TriedMove, played: Move, before position: Position) -> String? {
        if tried.move == played { return String(localized: "It's the move that was played.") }
        let move = position.san(for: played)
        return switch tried.againstPlayed {
        case .better: String(localized: "Better than \(move), which was played.")
        case .same: String(localized: "About as good as \(move), which was played.")
        case .worse: String(localized: "Worse than \(move), which was played.")
        case nil: nil
        }
    }
}

extension TriedMove.Name {
    /// The pin it gets. A move that is only good gets none, as in a review.
    var label: MoveLabel? {
        switch self {
        case .brilliant: .brilliant
        case .strong: .strong
        case .best: .best
        case .good: nil
        case .inaccuracy: .inaccuracy
        case .mistake: .mistake
        case .blunder: .blunder
        }
    }
}
