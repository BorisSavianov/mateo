extension Position {
    /// The legal move written as `san`, or nil if there is none or more than one.
    ///
    /// Reads what python-chess reads: `Nbd7`, `exd6`, `e8=Q` or `e8Q`, castling with letters or
    /// zeros, and the long forms `e2e4` and `Ng1f3`. Check and mark signs at the end are ignored.
    public func move(san: some StringProtocol) -> Move? {
        guard san.utf8.count <= 16 else { return nil }
        var text = Array(san.utf8)
        while let last = text.last, "+#!?".utf8.contains(last) { text.removeLast() }
        guard (2...7).contains(text.count) else { return nil }

        if text.first == UInt8(ascii: "O") || text.first == UInt8(ascii: "0") || text.first == UInt8(ascii: "o") {
            let spelled = text.map { $0 == UInt8(ascii: "0") || $0 == UInt8(ascii: "o") ? UInt8(ascii: "O") : $0 }
            let file: Int
            if spelled == Array("O-O".utf8) { file = 6 } else if spelled == Array("O-O-O".utf8) { file = 2 } else { return nil }
            return legalMoves().first { rookMove(castling: $0) != nil && $0.to.file == file }
        }

        var promotion: PieceKind?
        if let last = text.last, let kind = PieceKind(letter: Character(UnicodeScalar(last | 0x20))), kind != .pawn {
            promotion = kind
            text.removeLast()
            if text.last == UInt8(ascii: "=") { text.removeLast() }
        }

        func file(_ byte: UInt8) -> Int? { (97...104).contains(byte) ? Int(byte) - 97 : nil }
        func rank(_ byte: UInt8) -> Int? { (49...56).contains(byte) ? Int(byte) - 49 : nil }

        guard text.count >= 2, let toRank = rank(text.removeLast()), let toFile = file(text.removeLast()) else { return nil }
        let to = Square(file: toFile, rank: toRank)
        if text.last == UInt8(ascii: "x") || text.last == UInt8(ascii: "-") { text.removeLast() }

        var kind: PieceKind?
        if let first = text.first, (65...90).contains(first),
           let named = PieceKind(letter: Character(UnicodeScalar(first | 0x20))), named != .pawn {
            kind = named
            text.removeFirst()
        }
        var fromFile: Int?, fromRank: Int?
        if let first = text.first, let value = file(first) {
            fromFile = value
            text.removeFirst()
        }
        if let first = text.first, let value = rank(first) {
            fromRank = value
            text.removeFirst()
        }
        guard text.isEmpty else { return nil }

        // Without a piece letter it is a pawn, unless the whole starting square is given.
        let anyPiece = kind == nil && fromFile != nil && fromRank != nil
        if kind == nil, !anyPiece {
            kind = .pawn
            if fromFile == nil { fromFile = toFile }
        }

        var found: Move?
        for move in legalMoves() where move.to == to && move.promotion == promotion {
            if let fromFile, move.from.file != fromFile { continue }
            if let fromRank, move.from.rank != fromRank { continue }
            if let kind {
                if piece(on: move.from)?.kind != kind || rookMove(castling: move) != nil { continue }
            }
            guard found == nil else { return nil }
            found = move
        }
        return found
    }
}
