import ChessCore

/// The pieces on the board, each with an identity that survives its moves, so that it can be slid.
public struct PieceTokens: Equatable, Sendable {
    public struct Token: Equatable, Identifiable, Sendable {
        public let id: Int
        public var piece: Piece
        public var square: Square
    }

    public private(set) var all: [Token] = []
    private var nextID = 0

    public init(_ position: Position) { reset(position) }

    /// Replaces every piece, with new identities: for a new game or a jump to another position.
    public mutating func reset(_ position: Position) {
        all = []
        for square in Square.all {
            guard let piece = position.piece(on: square) else { continue }
            all.append(Token(id: nextID, piece: piece, square: square))
            nextID += 1
        }
    }

    /// Follows a legal move. `position` is the one before it.
    public mutating func apply(_ move: Move, in position: Position) {
        if let victim = position.capturedSquare(by: move) { all.removeAll { $0.square == victim } }
        if let rook = position.rookMove(castling: move), let index = all.firstIndex(where: { $0.square == rook.from }) {
            all[index].square = rook.to
        }
        guard let index = all.firstIndex(where: { $0.square == move.from }) else { return }
        all[index].square = move.to
        if let kind = move.promotion { all[index].piece = Piece(side: all[index].piece.side, kind: kind) }
    }
}
