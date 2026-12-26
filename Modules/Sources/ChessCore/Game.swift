public enum GameResult: Sendable, Hashable {
    case white, black, draw

    init(winner: Side) { self = winner == .white ? .white : .black }
}

public enum EndReason: Sendable, Hashable {
    case checkmate, resignation, time, stalemate, repetition, fifty, material, timeMaterial, agreement, other
}

public struct Outcome: Sendable, Hashable {
    public let result: GameResult
    public let reason: EndReason

    public init(_ result: GameResult, _ reason: EndReason) {
        self.result = result
        self.reason = reason
    }
}

/// One game from its starting position: the moves, and how it ended if it has.
public struct Game: Sendable, Hashable {
    public enum PlayError: Error, Equatable { case illegal, over }

    public let start: Position
    public private(set) var position: Position
    public private(set) var moves: [Move] = []
    public private(set) var outcome: Outcome?
    private var seen: [Position.RepetitionKey: Int]
    private var taken: [[PieceKind]] = [[], []]

    public init(start: Position = .start) {
        self.start = start
        position = start
        seen = [start.key: 1]
        outcome = judge()
    }

    public mutating func play(_ move: Move) throws(PlayError) {
        guard outcome == nil else { throw .over }
        guard position.legalMoves().contains(move) else { throw .illegal }
        if let victim = position.capturedSquare(by: move).flatMap({ position.piece(on: $0) }) {
            taken[position.sideToMove.index].append(victim.kind)
        }
        position = position.applying(move)
        moves.append(move)
        seen[position.key, default: 0] += 1
        outcome = judge()
    }

    public mutating func resign(_ side: Side) {
        guard outcome == nil else { return }
        outcome = Outcome(GameResult(winner: side.opposite), .resignation)
    }

    public mutating func agreeDraw() {
        guard outcome == nil else { return }
        outcome = Outcome(.draw, .agreement)
    }

    /// `side` ran out of time. It is a draw if the other side could never mate.
    public mutating func flag(_ side: Side) {
        guard outcome == nil else { return }
        outcome = position.canWin(side.opposite)
            ? Outcome(GameResult(winner: side.opposite), .time)
            : Outcome(.draw, .timeMaterial)
    }

    /// Ends the game the way its record says. It changes nothing if the rules have already ended it.
    public mutating func end(_ outcome: Outcome) {
        guard self.outcome == nil else { return }
        self.outcome = outcome
    }

    /// The pieces `side` has taken, pawns first.
    public func captured(by side: Side) -> [PieceKind] { taken[side.index].sorted() }

    private func judge() -> Outcome? {
        if position.legalMoves().isEmpty {
            return position.isCheck
                ? Outcome(GameResult(winner: position.sideToMove.opposite), .checkmate)
                : Outcome(.draw, .stalemate)
        }
        if position.isDeadByMaterial { return Outcome(.draw, .material) }
        if seen[position.key, default: 0] >= 3 { return Outcome(.draw, .repetition) }
        if position.halfmoveClock >= 100 { return Outcome(.draw, .fifty) }
        return nil
    }
}
