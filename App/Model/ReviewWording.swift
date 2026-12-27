import ChessCore
import Foundation
import GameSession
import Review
import Storage

/// The words of a review.
enum ReviewWording {
    static func name(_ label: MoveLabel) -> String {
        switch label {
        case .brilliant: String(localized: "Brilliant")
        case .strong: String(localized: "Strong")
        case .best: String(localized: "Best")
        case .opening: String(localized: "Opening")
        case .inaccuracy: String(localized: "Inaccuracy")
        case .mistake: String(localized: "Mistake")
        case .blunder: String(localized: "Blunder")
        case .missedWin: String(localized: "Missed win")
        }
    }

    /// `13.` before White's move and `13…` before Black's.
    static func number(before position: Position) -> String {
        "\(position.fullmoveNumber)\(position.sideToMove == .white ? "." : "…")"
    }

    /// `13…Rxf2 was a blunder`, from the position before the move.
    static func title(_ notation: String, _ label: MoveLabel?, before position: Position) -> String {
        let move = number(before: position) + notation
        return switch label {
        case .brilliant: String(localized: "\(move) was brilliant")
        case .strong: String(localized: "\(move) was a strong move")
        case .best: String(localized: "\(move) was the best move")
        case .opening: String(localized: "\(move) is an opening move")
        case .inaccuracy: String(localized: "\(move) was an inaccuracy")
        case .mistake: String(localized: "\(move) was a mistake")
        case .blunder: String(localized: "\(move) was a blunder")
        case .missedWin: String(localized: "\(move) missed a win")
        case nil: move
        }
    }

    /// How the game went, in so many moves.
    static func headline(_ record: GameRecord, you: Side?, halfMoves: Int) -> String {
        let moves = (halfMoves + 1) / 2
        let count = moves == 1 ? String(localized: "1 move") : String(localized: "\(moves) moves")
        switch record.result {
        case "1/2-1/2": return String(localized: "Draw in \(count)")
        case "1-0", "0-1":
            let winner: Side = record.result == "1-0" ? .white : .black
            if let you {
                return winner == you ? String(localized: "You won in \(count)") : String(localized: "You lost in \(count)")
            }
            return winner == .white ? String(localized: "White won in \(count)") : String(localized: "Black won in \(count)")
        default: return String(localized: "A game of \(count)")
        }
    }

    /// The opening and the time control, as far as they're known.
    static func subtitle(_ record: GameRecord, opening: String?) -> String {
        [opening, record.clock.flatMap { TimeControl($0) }.map { GameWording.time($0) }].compactMap { $0 }.joined(separator: ", ")
    }

    static func player(_ side: Side, _ record: GameRecord, you: Side?) -> String {
        if you == side { return String(localized: "You") }
        if let name = record.name(of: side) { return name }
        if let computer = record.computer, record.kind == .computer { return GameWording.strength(computer.label) }
        return StatusWording.name(side)
    }

    /// From White's side, in pawns, or the moves to mate: `+2.7`, `0.0`, `#-3`.
    static func score(_ score: Score) -> String {
        switch score {
        case .mate(let moves): "#\(moves)"
        case .centipawns(let value):
            // Chess writes its scores with a point, like the rest of the app's US English.
            abs(value) < 5 ? "0.0" : (Double(value) / 100).formatted(
                .number.precision(.fractionLength(1)).sign(strategy: .always()).locale(Locale(identifier: "en_US")))
        }
    }

    /// A line of moves as it's written, with its numbers: `13…Bg5+ 14.Kb1 Rf4`.
    static func line(_ moves: [Move], from start: Position) -> String {
        var position = start, words: [String] = []
        for move in moves {
            guard position.legalMoves().contains(move) else { break }
            let numbered = position.sideToMove == .white || words.isEmpty
            words.append((numbered ? number(before: position) : "") + position.san(for: move))
            position = position.applying(move)
        }
        return words.joined(separator: " ")
    }
}
