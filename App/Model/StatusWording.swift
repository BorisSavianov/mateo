import ChessCore
import Foundation

/// The words in the trays above and below the board.
enum StatusWording {
    static func name(_ side: Side) -> String {
        side == .white ? String(localized: "White") : String(localized: "Black")
    }

    /// `lastMove` is the last move in words; it belongs to the side that is not to move.
    static func status(for side: Side, in game: Game, lastMove: String?) -> String {
        if let outcome = game.outcome { return ending(outcome, for: side) }
        var parts: [String] = []
        if side == game.position.sideToMove {
            parts.append(game.position.isCheck ? String(localized: "In check") : String(localized: "To move"))
        } else if let lastMove {
            parts.append(lastMove)
        }
        if let ahead = ahead(side, in: game) { parts.append(parts.isEmpty ? capitalized(ahead) : ahead) }
        return parts.joined(separator: ", ")
    }

    static func ahead(_ side: Side, in game: Game) -> String? {
        let lead = side == .white ? game.position.materialBalance : -game.position.materialBalance
        guard lead > 0 else { return nil }
        return lead == 1 ? String(localized: "a pawn ahead") : String(localized: "\(lead) points ahead")
    }

    static func capitalized(_ words: String) -> String { words.prefix(1).uppercased() + words.dropFirst() }

    private static func ending(_ outcome: Outcome, for side: Side) -> String {
        if outcome.result == .draw {
            return switch outcome.reason {
            case .stalemate: String(localized: "Draw by stalemate")
            case .repetition: String(localized: "Draw by repetition")
            case .fifty: String(localized: "Draw by the fifty-move rule")
            case .material: String(localized: "Draw, too little material to mate")
            case .timeMaterial: String(localized: "Draw, time ran out but mate was impossible")
            case .agreement: String(localized: "Draw by agreement")
            default: String(localized: "Draw")
            }
        }
        let won = (outcome.result == .white) == (side == .white)
        return switch outcome.reason {
        case .checkmate: won ? String(localized: "Wins by checkmate") : String(localized: "Checkmated")
        case .resignation: won ? String(localized: "Wins by resignation") : String(localized: "Resigned")
        case .time: won ? String(localized: "Wins on time") : String(localized: "Out of time")
        default: won ? String(localized: "Wins") : String(localized: "Lost")
        }
    }
}
