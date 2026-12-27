import ChessCore

/// How a game is put into numbers for Maia-3, and where each move's score is in its answer.
enum MaiaInput {
    static let positions = 8, planes = 12, squares = 64, scores = 4352
    static let count = squares * planes * positions

    /// The last eight positions, oldest first. With fewer, the oldest is repeated.
    static func history(of game: Game) -> [Position] {
        history(of: game.moves.reduce(into: [game.start]) { $0.append($0.last!.applying($1)) })
    }

    static func history(of all: [Position]) -> [Position] {
        let last = Array(all.suffix(positions))
        return Array(repeating: last[0], count: positions - last.count) + last
    }

    /// For every square, twelve ones or zeros for each position. Each position is seen by its side to move,
    /// whose own pieces come first.
    static func fill(_ numbers: UnsafeMutableBufferPointer<Float16>, with history: [Position]) {
        numbers.update(repeating: 0)
        for (age, position) in history.enumerated() {
            let side = position.sideToMove
            for square in Square.all {
                guard let piece = position.piece(on: square) else { continue }
                let plane = piece.kind.rawValue + (piece.side == side ? 0 : 6)
                numbers[seen(square, by: side) * planes * positions + age * planes + plane] = 1
            }
        }
    }

    static func index(of move: Move, by side: Side) -> Int {
        let from = seen(move.from, by: side), to = seen(move.to, by: side)
        guard let promotion = move.promotion else { return from * squares + to }
        return squares * squares + from % 8 * 32 + to % 8 * 4 + (PieceKind.queen.rawValue - promotion.rawValue)
    }

    /// Black sees the board from the other end, with the files as they are.
    private static func seen(_ square: Square, by side: Side) -> Int { side == .white ? square.index : square.index ^ 56 }
}
