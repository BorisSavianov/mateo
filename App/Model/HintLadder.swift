import BoardUI
import ChessCore
import Foundation
import Review

/// Help in three steps: the idea in words, then the piece, then the square.
struct HintLadder: Equatable {
    let move: Move
    /// What is said at the first step, with no square named.
    let idea: String
    private(set) var rung = 1

    /// `line` is the best line from `position`. `theme` is a puzzle's stored pattern, which is used where it has a name.
    init?(_ position: Position, line: [Move], theme: String? = nil) {
        guard let move = line.first, position.legalMoves().contains(move) else { return nil }
        self.move = move
        idea = theme.flatMap(PatternNames.name).map { String(localized: "Theme: \($0).") }
            ?? CoachWording.idea(Idea(position, line: line))
    }

    mutating func climb() { rung = min(rung + 1, 3) }

    /// What the board marks at this step.
    var boardHint: BoardController.Hint? {
        rung == 1 ? nil : .init(from: move.from, to: rung == 3 ? move.to : nil)
    }

    func words(in position: Position) -> String {
        switch rung {
        case 1: idea
        case 2: position.piece(on: move.from).map { String(localized: "Try the \(BoardWording.name($0.kind)) on \(move.from.name)") } ?? idea
        default: BoardWording.move(move, in: position)
        }
    }

    /// What the button says once this many steps are taken, or nil when there are no more.
    static func button(after rung: Int) -> LocalizedStringResource? {
        switch rung {
        case 0: "Hint"
        case 1: "Show the piece"
        case 2: "Show the square"
        default: nil
        }
    }
}
