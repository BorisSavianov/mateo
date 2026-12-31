import ChessCore

/// A lesson's position played to its end against the engine.
public struct PlayOut: Sendable, Equatable {
    public enum Verdict: Sendable, Equatable { case goOn, reached, thrown }

    private let goal: LessonPosition.Goal
    private let side: Side

    public init(goal: LessonPosition.Goal, side: Side) {
        self.goal = goal
        self.side = side
    }

    /// Call after your move and again after the reply. `chance` is yours, out of 100.
    public mutating func judge(_ game: Game, chance: Double) -> Verdict {
        if let outcome = game.outcome {
            if outcome.result == (side == .white ? .white : .black) { return .reached }
            // A draw is what holding is for.
            if outcome.result == .draw, goal != .queen { return .reached }
            return .thrown
        }
        let repliedTo = game.position.sideToMove == side
        switch goal {
        case .queen:
            if chance < 80 { return .thrown }
            return repliedTo && queens(game.position) > queens(game.start) ? .reached : .goOn
        case .hold(let moves):
            if chance < 30 { return .thrown }
            let youStarted = game.start.sideToMove == side
            let made = game.moves.indices.count { $0.isMultiple(of: 2) == youStarted }
            return repliedTo && made >= moves ? .reached : .goOn
        }
    }

    private func queens(_ position: Position) -> Int {
        let queen = Piece(side: side, kind: .queen)
        return Square.all.count { position.piece(on: $0) == queen }
    }
}
