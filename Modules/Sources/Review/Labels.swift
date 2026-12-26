import ChessCore

/// What a move is called. Most moves get no label.
public enum MoveLabel: Sendable, Hashable, CaseIterable {
    case missedWin, blunder, mistake, inaccuracy, opening, brilliant, strong, best
}

/// The first pass's figures for one move, all from the side of the player who made it.
struct Figures {
    let position: Position
    let move: Move
    /// Whether it was the only legal move.
    let isForced: Bool
    /// The winning chance with the best move, once this move was made, and with the second-best move.
    let before, after: Double
    let second: Double?
    let isFirstChoice: Bool
    let isRecapture: Bool
    /// Maia-3's chance of the move, in thousandths.
    let found: Int
    let isOpening: Bool

    var loss: Double { isFirstChoice ? 0 : max(0, before - after) }
    /// Fewer than one player in three at this level finds it.
    var isHardToFind: Bool { found * 3 < 1000 }
}

/// The table of section 14.
enum LabelRules {
    /// The first row that fits. `confirms` says whether the second pass agrees with a row that needs it.
    static func label(_ figures: Figures, after previous: Figures?, confirms: (MoveLabel) -> Bool) -> MoveLabel? {
        if figures.isForced { return nil }
        if let previous, isMissedWin(figures, after: previous) { return .missedWin }
        if figures.loss >= 20 { return .blunder }
        if figures.loss >= 10 { return .mistake }
        if figures.loss >= 5 { return .inaccuracy }
        if figures.isOpening { return .opening }
        if isBrilliant(figures), confirms(.brilliant) { return .brilliant }
        if isStrong(figures), confirms(.strong) { return .strong }
        if figures.isFirstChoice, let second = figures.second, figures.before - second >= 5 { return .best }
        return nil
    }

    /// Whether the rules of Brilliant or Strong also hold with the second pass's lines, which are best first.
    static func confirms(_ label: MoveLabel, _ figures: Figures, with lines: [ScoredLine]) -> Bool {
        guard let index = lines.firstIndex(where: { $0.moves.first == figures.move }) else { return false }
        let chances = lines.map { $0.score.winningChance(for: figures.position.sideToMove) }
        guard let second = chances.indices.filter({ $0 != index }).map({ chances[$0] }).max() else { return false }
        let own = chances[index]
        return switch label {
        case .brilliant: (index == 0 || chances[0] - own < 2) && own >= 50 && second < 90 && own - second >= 5
        case .strong: index == 0 && own - second >= 10 && own > 10 && second < 90
        default: true
        }
    }

    private static func isMissedWin(_ figures: Figures, after previous: Figures) -> Bool {
        // What the player's chance was before the opponent's last move.
        let earlier = 100 - previous.before
        return figures.before >= 75 && figures.loss >= 10 && figures.after >= 40 && previous.loss >= 10
            && figures.after >= earlier - 5
    }

    private static func isBrilliant(_ figures: Figures) -> Bool {
        guard !figures.position.isCheck, figures.move.promotion == nil, !figures.isRecapture,
              figures.isFirstChoice || figures.loss < 2, figures.after >= 50,
              let second = figures.second, second < 90, figures.after - second >= 5,
              figures.isHardToFind else { return false }
        // Last, because it is the one that takes work.
        return Exchange.isSacrifice(figures.move, in: figures.position)
    }

    private static func isStrong(_ figures: Figures) -> Bool {
        guard figures.isFirstChoice, let second = figures.second else { return false }
        return figures.before - second >= 10 && figures.before > 10 && second < 90
            && !figures.isRecapture && figures.isHardToFind
    }
}
