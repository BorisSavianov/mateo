import ChessCore

/// Who can win what by taking, for the risk that makes a move a sacrifice (data reference, section 14).
enum Exchange {
    /// What the side to move wins by taking on `square`, both sides free to stop. The cheapest piece takes first.
    static func gain(on square: Square, in position: Position) -> Int {
        guard let victim = position.piece(on: square) else { return 0 }
        // Of two equally cheap pieces the one on the higher square goes first, so that the answer never varies.
        let capture = position.legalMoves()
            .filter { $0.to == square }
            .min { (cost(of: $0, in: position), -$0.from.index) < (cost(of: $1, in: position), -$1.from.index) }
        guard let capture else { return 0 }
        return max(0, victim.kind.value - gain(on: square, in: position.applying(capture)))
    }

    /// The most the opponent can then win by taking a piece that isn't a pawn, minus what the move itself took.
    static func risk(of move: Move, in position: Position) -> Int {
        let taken = position.capturedSquare(by: move).flatMap { position.piece(on: $0) }?.kind.value ?? 0
        let next = position.applying(move)
        // A legal move onto an occupied square takes what is there.
        let targets = Set(next.legalMoves().map(\.to)).filter { next.piece(on: $0).map { $0.kind != .pawn } ?? false }
        return (targets.map { gain(on: $0, in: next) }.max() ?? 0) - taken
    }

    /// Whether `move` risks two points or more, where another move would have risked at least two less.
    static func isSacrifice(_ move: Move, in position: Position) -> Bool {
        let mine = risk(of: move, in: position)
        // A negative risk counts as none.
        return mine >= 2 && position.legalMoves().contains { max(0, risk(of: $0, in: position)) <= mine - 2 }
    }

    private static func cost(of move: Move, in position: Position) -> Int {
        let kind = position.piece(on: move.from)!.kind
        return kind == .king ? 100 : kind.value
    }
}
