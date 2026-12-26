extension Position {
    /// Standard algebraic notation for a legal move, such as `Nbd7`, `exd6` or `O-O#`.
    public func san(for move: Move) -> String {
        guard let piece = piece(on: move.from) else { return move.uci }
        var text: String
        if rookMove(castling: move) != nil {
            text = move.to.file == 6 ? "O-O" : "O-O-O"
        } else {
            let isCapture = capturedSquare(by: move) != nil
            if piece.kind == .pawn {
                text = isCapture ? String(move.from.name.prefix(1)) + "x" : ""
            } else {
                text = piece.kind.letter.uppercased()
                let rivals = legalMoves().filter {
                    $0.to == move.to && $0.from != move.from && self.piece(on: $0.from)?.kind == piece.kind
                }
                if !rivals.isEmpty {
                    if !rivals.contains(where: { $0.from.file == move.from.file }) {
                        text += move.from.name.prefix(1)
                    } else if !rivals.contains(where: { $0.from.rank == move.from.rank }) {
                        text += move.from.name.suffix(1)
                    } else {
                        text += move.from.name
                    }
                }
                if isCapture { text += "x" }
            }
            text += move.to.name
            if let promotion = move.promotion { text += "=" + promotion.letter.uppercased() }
        }
        let next = applying(move)
        if next.isCheck { text += next.legalMoves().isEmpty ? "#" : "+" }
        return text
    }
}
