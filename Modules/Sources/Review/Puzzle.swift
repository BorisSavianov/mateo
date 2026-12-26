import ChessCore

/// A win or a save that was missed, to be solved later (data reference, section 16).
public struct Puzzle: Sendable, Hashable {
    /// The half-move that slipped, counted from 1. The puzzle starts from the position before it.
    public var at: Int
    /// The side that solves it.
    public var side: Side
    /// A missed win; otherwise a missed save.
    public var win: Bool
    /// The solver's moves and the opponent's answers, beginning with the solver's.
    public var moves: [Move]

    public init(at: Int, side: Side, win: Bool, moves: [Move]) {
        self.at = at
        self.side = side
        self.win = win
        self.moves = moves
    }

    /// The puzzle with the opponent's `reply` and the solver's `best` answer, where `scores` are those of the
    /// position after the reply. Nil where the line ends: after three moves of the solver's, or once no move
    /// stands twenty points above the next.
    public func extended(reply: Move, best: Move, scores: PositionScore) -> Puzzle? {
        let chance = scores.best.winningChance(for: side)
        // Without a second score there is no other move to mistake it for.
        let standsOut = scores.second.map { chance - $0.winningChance(for: side) >= 20 } ?? true
        guard moves.count < 5, standsOut else { return nil }
        var longer = self
        longer.moves += [reply, best]
        return longer
    }

    /// The puzzle a mistake, blunder or missed win gives, if it gives one. Its line starts with the best move;
    /// `extended` adds to it as the positions that follow are searched.
    init?(at: Int, label: MoveLabel?, figures: Figures, line: [Move]) {
        guard label == .mistake || label == .blunder || label == .missedWin,
              let second = figures.second, figures.before - second >= 20, let best = line.first else { return nil }
        let missedWin = figures.before >= 75 && figures.after < 75
        let missedSave = figures.before >= 40 && figures.before < 75 && figures.after < 25
        guard missedWin || missedSave else { return nil }
        self.init(at: at, side: figures.position.sideToMove, win: missedWin, moves: [best])
    }
}
