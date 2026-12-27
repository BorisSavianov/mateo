import BoardUI
import ChessCore
import Engines
import Foundation
import GameSession
import Storage

/// The words of a game against the computer.
enum GameWording {
    static func strength(_ label: Int) -> String { String(localized: "About \(String(label))") }

    static func opponent(_ record: GameRecord) -> String {
        if record.kind == .devices { return LinkWording.otherTitle }
        guard let computer = record.computer else { return String(localized: "Computer") }
        return computer.isStockfish ? "Stockfish" : strength(computer.label)
    }

    static func name(_ choice: NewGameChoice.Strength) -> String {
        switch choice { case .about(let label): strength(label); case .stockfish: "Stockfish" }
    }

    static func name(_ style: Style) -> String {
        switch style {
        case .natural: String(localized: "Natural")
        case .aggressive: String(localized: "Aggressive")
        case .solid: String(localized: "Solid")
        case .tricky: String(localized: "Tricky")
        }
    }

    /// Only what was measured (A-038).
    static func detail(_ style: Style) -> String {
        switch style {
        case .natural: String(localized: "Plays like a person of this strength.")
        case .aggressive: String(localized: "Gives check more often.")
        case .solid: String(localized: "Trades pieces and castles more often.")
        case .tricky: String(localized: "Likes moves whose obvious reply is a mistake.")
        }
    }

    static func hint(_ hint: GameModel.Hint, in position: Position) -> String? {
        switch hint {
        case .none: nil
        case .asked: String(localized: "Looking for a move")
        case .piece(let move):
            position.piece(on: move.from).map { String(localized: "Try the \(BoardWording.name($0.kind)) on \(move.from.name)") }
        case .move(let move): BoardWording.move(move, in: position)
        case .failed: String(localized: "No hint just now")
        }
    }

    /// What stands under the name of `side`. The last move belongs to the side that isn't to move.
    static func status(for side: Side, you: Side, in game: Game, lastMove: String?, lookingBack: Bool = false,
                       hint: GameModel.Hint = .none, draw: GameSession.DrawOffer = .none,
                       failed: Bool = false, problem: DatabaseProblem? = nil, notice: String? = nil) -> String {
        if side == you, let problem { return saving(problem) }
        if side == you, let notice, !lookingBack, game.outcome == nil { return notice }
        if game.outcome != nil { return StatusWording.status(for: side, in: game, lastMove: lastMove) }
        var parts: [String] = []
        if side != you, draw != .none, !lookingBack {
            return draw == .asked ? String(localized: "Thinking about the draw") : String(localized: "Plays on, no draw")
        }
        if side != game.position.sideToMove {
            if let lastMove { parts.append(lastMove) }
        } else if lookingBack {
            parts.append(String(localized: "Looking back"))
        } else if side == you, let words = Self.hint(hint, in: game.position) {
            return words
        } else if side == you {
            parts.append(game.position.isCheck ? String(localized: "You're in check") : String(localized: "Your move"))
        } else {
            parts.append(failed ? String(localized: "Couldn't find a move") : String(localized: "Thinking"))
        }
        if let ahead = StatusWording.ahead(side, in: game) { parts.append(parts.isEmpty ? StatusWording.capitalized(ahead) : ahead) }
        return parts.joined(separator: ", ")
    }

    static func saving(_ problem: DatabaseProblem) -> String {
        #if os(macOS)
        problem == .full ? String(localized: "Not saved, your Mac is full") : String(localized: "Not saved")
        #else
        problem == .full ? String(localized: "Not saved, your iPhone is full") : String(localized: "Not saved")
        #endif
    }

    /// The title over an unfinished game, and the line under it.
    static func title(_ saved: UnfinishedGame) -> String {
        guard let state = saved.state else { return String(localized: "This game can't be read") }
        return state.game.position.sideToMove == (saved.record.played ?? .white) ? String(localized: "Your move") : String(localized: "Their move")
    }

    static func detail(_ saved: UnfinishedGame) -> String {
        let name = opponent(saved.record)
        guard let state = saved.state else { return name }
        guard let left = state.clocks(at: .zero) else { return String(localized: "\(name), move \(state.game.position.fullmoveNumber)") }
        return String(localized: "\(name), \(GameClock.Reading.text(left[saved.record.played ?? .white])) on your clock")
    }

    /// `10 min`, `15+10`, or `45 s`.
    static func time(_ control: TimeControl) -> String {
        let minutes = control.base / 60, seconds = control.base % 60
        if control.increment > 0 {
            return seconds == 0 ? "\(minutes)+\(control.increment)" : "\(minutes):\(String(format: "%02d", seconds))+\(control.increment)"
        }
        return seconds == 0 ? String(localized: "\(minutes) min") : String(localized: "\(control.base) s")
    }

    static func library(_ problem: DatabaseProblem) -> (title: String, text: String) {
        switch problem {
        case .newer: (String(localized: "Update Mateo"),
                      String(localized: "Your games were saved by a newer version of this app. Nothing was changed."))
        case .damaged: (String(localized: "Your games can't be read"),
                        String(localized: "The file they're in is damaged. Mateo keeps it and starts with another one."))
        case .full: (String(localized: "No room left"),
                     String(localized: "Mateo needs a little free space for your games. Nothing was changed."))
        case .updateFailed: (String(localized: "The update didn't finish"),
                             String(localized: "Your games are as they were. This version of Mateo can't open them yet."))
        default: (String(localized: "Your games can't be opened"), String(localized: "Nothing was changed. Try again in a moment."))
        }
    }
}
