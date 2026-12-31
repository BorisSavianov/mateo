import ChessCore

/// What a hint says before it names a piece: the first of these that the board proves about the best line.
public enum Idea: Sendable, Hashable {
    /// The side to move mates in this many of its moves.
    case mate(Int)
    case pattern(Reason.Pattern)
    /// The most valuable piece it comes to take.
    case wins(PieceKind)
    /// One of its own pieces would be taken, and the move sees to it.
    case saves(PieceKind)
    case check
    /// Nothing is won by force.
    case quiet

    /// `line` is the best line from `position`.
    public init(_ position: Position, line: [Move]) {
        guard let first = line.first, position.legalMoves().contains(first) else {
            self = .quiet
            return
        }
        let side = position.sideToMove
        if let moves = Self.mate(position, line) {
            self = .mate(moves)
        } else if let tactic = Tactic.find(in: position, line: line) {
            self = .pattern(tactic.pattern)
        } else if let count = Count(position, line), count.balance > 0,
                  let kind = count.material(gainedBy: side).taken.max() {
            self = .wins(kind)
        } else if let kind = Self.rescued(position, by: first) {
            self = .saves(kind)
        } else if position.applying(first).isCheck {
            self = .check
        } else {
            self = .quiet
        }
    }

    private static func mate(_ start: Position, _ line: [Move]) -> Int? {
        var position = start
        for move in line {
            guard position.legalMoves().contains(move) else { return nil }
            position = position.applying(move)
        }
        guard position.sideToMove != start.sideToMove, position.isCheck, position.legalMoves().isEmpty else { return nil }
        return (line.count + 1) / 2
    }

    /// The most valuable piece, not a pawn, that the other side could win if it were its turn, and can't after `move`.
    private static func rescued(_ position: Position, by move: Move) -> PieceKind? {
        guard !position.isCheck, let passed = passing(position) else { return nil }
        let after = position.applying(move)
        let threatened = Square.all.compactMap { square -> (Square, PieceKind)? in
            guard let piece = position.piece(on: square), piece.side == position.sideToMove,
                  piece.kind != .pawn, piece.kind != .king, Exchange.gain(on: square, in: passed) >= 1 else { return nil }
            return (square, piece.kind)
        }.sorted { $0.1 > $1.1 }
        return threatened.first { square, _ in Exchange.gain(on: move.from == square ? move.to : square, in: after) == 0 }?.1
    }

    /// The same position with the other side to move.
    private static func passing(_ position: Position) -> Position? {
        var fields = position.fen.split(separator: " ").map(String.init)
        guard fields.count == 6 else { return nil }
        fields[1] = fields[1] == "w" ? "b" : "w"
        fields[3] = "-"
        return try? Position(fen: fields.joined(separator: " "))
    }
}
