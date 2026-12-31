import ChessCore

/// A move you try where the game played another, or a puzzle wants another: what it is called, by the same
/// thresholds as a review's labels, what answers it, and why, where the board proves it.
public struct TriedMove: Sendable, Hashable {
    public enum Name: Sendable, Hashable { case brilliant, strong, best, good, inaccuracy, mistake, blunder }
    /// Against the move that was played. Within two points of winning chance they're about the same.
    public enum Comparison: Sendable, Hashable { case better, same, worse }

    public let move: Move
    /// Best here may still earn Brilliant or Strong, which the review knows and this doesn't.
    public var name: Name
    /// What it gives away of the winning chance, out of 100: nothing if it is the engine's first choice.
    public let loss: Double
    /// The other side's best answer.
    public let reply: Move?
    /// Only for a move that loses five points or more.
    public let reason: Reason?
    /// Nil without a move played, or when this is that move.
    public let againstPlayed: Comparison?
    /// Loses less than five points, so it's as good an answer as the best (data reference, section 14).
    public var counts: Bool { loss < 5 }

    /// `best` is the best line of the position, and `after` the one that follows the move, nil where the move ends
    /// the game. `played` is the game's move and the mover's chance once it was made.
    public init(_ position: Position, _ move: Move, best: ScoredLine, after: ScoredLine?, played: (move: Move, chance: Double)? = nil) {
        let side = position.sideToMove
        let white = after?.score.winningChance(for: .white) ?? GameReview.chanceOfAFinishedGame(position.applying(move))
        let chance = side == .white ? white : 100 - white
        let isBest = best.moves.first == move
        let loss = isBest ? 0 : max(0, best.score.winningChance(for: side) - chance)
        self.move = move
        self.loss = loss
        name = loss >= 20 ? .blunder : loss >= 10 ? .mistake : loss >= 5 ? .inaccuracy : isBest ? .best : .good
        reply = after?.moves.first
        reason = loss < 5 ? nil : Explain.slip(position, move, before: best.score, after: after?.score, best: best.moves,
                                               reply: after?.moves ?? [])
        againstPlayed = played.flatMap { played in
            guard played.move != move else { return nil }
            return chance - played.chance > 2 ? .better : chance - played.chance < -2 ? .worse : .same
        }
    }
}

extension ReviewInput {
    /// Brilliant or Strong, if the best move at this half-move, counted from 1, would have been called that had it
    /// been played. `found` is Maia-3's chance of it, in thousandths. Both need the deeper lines.
    public func praise(for move: Move, at halfMove: Int, found: Int) -> MoveLabel? {
        let index = halfMove - 1
        guard moves.indices.contains(index), scores.indices.contains(index), lines.indices.contains(index),
              lines[index].first == move, let score = scores[index], let deep = secondPass[halfMove] else { return nil }
        var position = start, previous: Position?
        for earlier in moves.prefix(index) {
            previous = position
            position = position.applying(earlier)
        }
        let legal = position.legalMoves()
        guard legal.contains(move) else { return nil }
        let side = position.sideToMove
        let before = score.best.winningChance(for: side)
        let isRecapture = previous.map { $0.capturedSquare(by: moves[index - 1]) != nil } == true
            && moves[index - 1].to == move.to && position.capturedSquare(by: move) != nil
        let figures = Figures(position: position, move: move, isForced: legal.count == 1, before: before, after: before,
                              second: score.second?.winningChance(for: side), isFirstChoice: true, isRecapture: isRecapture,
                              found: found, isOpening: false)
        let label = LabelRules.label(figures, after: nil) { LabelRules.confirms($0, figures, with: deep) }
        return label == .brilliant || label == .strong ? label : nil
    }
}
