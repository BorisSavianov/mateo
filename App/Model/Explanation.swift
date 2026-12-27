import BoardUI
import ChessCore
import Foundation
import Review

/// What a review says about one move, and what it points at on the board.
struct Explanation: Equatable {
    /// Such as "Loses a knight."
    let summary: String
    /// One sentence for each number.
    let points: [String]
    let notes: BoardController.Notes
    /// The sentences tell the better move, so they wait until you've found it or asked for it.
    let givesItAway: Bool

    init(_ reason: Reason) {
        let text = reason.text
        summary = text.summary
        points = text.points
        var numbers: [Square: Int] = [:]
        for (index, mark) in reason.marks.enumerated() where numbers[mark.square] == nil { numbers[mark.square] = index + 1 }
        givesItAway = switch reason.claim {
        case .misses, .missesMate: true
        default: false
        }
        notes = .init(arrows: Self.arrows(reason), numbers: numbers)
    }

    /// What may be shown now.
    func shown(answered: Bool) -> (points: [String], notes: BoardController.Notes?) {
        givesItAway && !answered ? ([], nil) : (points, notes)
    }

    /// The moves that prove it, of pieces that stand where the board shows them: after the move played, or before
    /// it if the reason is about a better one.
    private static func arrows(_ reason: Reason) -> [Move] {
        let line = reason.line.moves
        guard let first = line.first else { return [] }
        let positions = line.reduce(into: [reason.position]) { $0.append($0.last!.applying($1)) }
        let shown: Int, wanted: [Int]
        switch reason.claim {
        case .misses, .missesMate: return [first]
        // These lines weren't played, and the board shows the move that was.
        case .saves, .avoidsMate: return []
        case .loses, .allowsMate: (shown, wanted) = (1, [1] + captures(reason))
        case .wins, .forcesMate: (shown, wanted) = (1, captures(reason))
        }
        var arrows: [Move] = []
        for ply in wanted where line.indices.contains(ply) && ply >= shown {
            let move = line[ply]
            guard positions[shown].piece(on: move.from) == positions[ply].piece(on: move.from),
                  !arrows.contains(where: { $0.from == move.from && $0.to == move.to }) else { continue }
            arrows.append(move)
        }
        return Array(arrows.prefix(3))
    }

    /// The moves of the line that take a piece the reason names.
    private static func captures(_ reason: Reason) -> [Int] {
        var position = reason.position, found: [Int] = []
        for (ply, move) in reason.line.moves.enumerated() {
            if let square = position.capturedSquare(by: move), reason.marks.contains(where: { $0.role == .taken && $0.square == square && $0.ply == ply }) {
                found.append(ply)
            }
            position = position.applying(move)
        }
        return found
    }
}

/// How often players find a move, in words. Maia-3's figure is an estimate, so it's never given as a percentage.
enum HowOften {
    /// `found` in thousandths. `yours` says whether it was your move, and so your level.
    static func words(_ found: Int, best: Bool, yours: Bool) -> String {
        let players = yours ? String(localized: "players at your level") : String(localized: "players at this level")
        let move = best ? String(localized: "the best move") : String(localized: "this move")
        return switch found {
        case 950...: String(localized: "Nearly all \(players) find \(move).")
        case 850...: String(localized: "About 9 in 10 \(players) find \(move).")
        case 700...: String(localized: "About 3 in 4 \(players) find \(move).")
        case 580...: String(localized: "About 2 in 3 \(players) find \(move).")
        case 420...: String(localized: "About half the \(players) find \(move).")
        case 10...: String(localized: "About 1 in \(max(3, Int((1000 / Double(found)).rounded()))) \(players) find \(move).")
        default: String(localized: "Fewer than 1 in 100 \(players) find \(move).")
        }
    }
}
