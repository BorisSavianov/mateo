extension Position {
    public func legalMoves() -> [Move] {
        pseudoLegalMoves().filter { !leavesKingAttacked($0) }
    }

    /// The square of the piece `move` would take: its target, or the pawn passed in passing.
    public func capturedSquare(by move: Move) -> Square? {
        if piece(on: move.to) != nil { return move.to }
        guard move.to == enPassant, move.from.file != move.to.file, piece(on: move.from)?.kind == .pawn else { return nil }
        return Square(file: move.to.file, rank: move.from.rank)
    }

    /// The rook's move, if `move` is castling.
    public func rookMove(castling move: Move) -> (from: Square, to: Square)? {
        guard abs(move.to.file - move.from.file) == 2, piece(on: move.from)?.kind == .king else { return nil }
        let (from, to) = move.to.file == 6 ? (7, 5) : (0, 3)
        return (Square(file: from, rank: move.from.rank), Square(file: to, rank: move.from.rank))
    }

    /// The position after a legal move.
    public func applying(_ move: Move) -> Position {
        guard let piece = piece(on: move.from) else { preconditionFailure("no piece on \(move.from.name)") }
        let isCapture = capturedSquare(by: move) != nil
        var next = self
        next.movePieces(move)
        next.enPassant = nil
        for entry in CastlingRights.all
        where [move.from.index, move.to.index].contains(where: { $0 == entry.king || $0 == entry.rook }) {
            next.castling.remove(entry.right)
        }
        next.halfmoveClock = piece.kind == .pawn || isCapture ? 0 : halfmoveClock + 1
        if sideToMove == .black { next.fullmoveNumber += 1 }
        next.sideToMove = sideToMove.opposite
        if piece.kind == .pawn, abs(move.to.index - move.from.index) == 16 {
            next.enPassant = Square(index: (move.from.index + move.to.index) / 2)
            if !next.hasEnPassantCapture { next.enPassant = nil }
        }
        return next
    }

    var hasEnPassantCapture: Bool {
        guard let enPassant else { return false }
        let pawns = kinds[0] & sides[sideToMove.index] & Attacks.pawn[sideToMove.opposite.index][enPassant.index]
        var found = false
        pawns.forEachSquare { from in
            if !leavesKingAttacked(Move(from: Square(index: from), to: enPassant)) { found = true }
        }
        return found
    }

    private func leavesKingAttacked(_ move: Move) -> Bool {
        var next = self
        next.movePieces(move)
        return next.isAttacked(next.kingIndex(sideToMove), by: sideToMove.opposite)
    }

    /// Moves the pieces only. `applying` also updates turn, rights and counters.
    private mutating func movePieces(_ move: Move) {
        guard let piece = piece(on: move.from) else { return }
        let rook = rookMove(castling: move)
        if let victim = capturedSquare(by: move) { clear(victim) }
        clear(move.from)
        put(Piece(side: piece.side, kind: move.promotion ?? piece.kind), on: move.to)
        if let rook {
            clear(rook.from)
            put(Piece(side: piece.side, kind: .rook), on: rook.to)
        }
    }

    /// Every move that follows how pieces go, including ones that would leave the king attacked.
    private func pseudoLegalMoves() -> [Move] {
        var moves: [Move] = []
        moves.reserveCapacity(64)
        let own = sides[sideToMove.index], enemy = sides[sideToMove.opposite.index], occupied = own | enemy

        func add(_ from: Int, _ targets: UInt64) {
            targets.forEachSquare { moves.append(Move(from: Square(index: from), to: Square(index: $0))) }
        }
        func addPawn(_ from: Int, _ to: Int) {
            if to >= 56 || to < 8 {
                for kind in [PieceKind.queen, .rook, .bishop, .knight] {
                    moves.append(Move(from: Square(index: from), to: Square(index: to), promotion: kind))
                }
            } else {
                moves.append(Move(from: Square(index: from), to: Square(index: to)))
            }
        }

        let forward = sideToMove == .white ? 8 : -8
        let startRank = sideToMove == .white ? 1 : 6
        let takeable = enemy | (enPassant?.bit ?? 0)
        (kinds[0] & own).forEachSquare { from in
            let one = from + forward
            if occupied & (1 << UInt64(one)) == 0 {
                addPawn(from, one)
                if from / 8 == startRank, occupied & (1 << UInt64(one + forward)) == 0 { addPawn(from, one + forward) }
            }
            (Attacks.pawn[sideToMove.index][from] & takeable).forEachSquare { addPawn(from, $0) }
        }
        (kinds[1] & own).forEachSquare { add($0, Attacks.knight[$0] & ~own) }
        ((kinds[2] | kinds[4]) & own).forEachSquare { add($0, Attacks.bishop($0, occupied) & ~own) }
        ((kinds[3] | kinds[4]) & own).forEachSquare { add($0, Attacks.rook($0, occupied) & ~own) }
        (kinds[5] & own).forEachSquare { add($0, Attacks.king[$0] & ~own) }

        for entry in CastlingRights.all where entry.side == sideToMove && castling.contains(entry.right) {
            let kingside = entry.rook > entry.king
            let step = kingside ? 1 : -1
            let between = stride(from: entry.king + step, to: entry.rook, by: step)
            let path = [entry.king, entry.king + step, entry.king + 2 * step]
            if between.allSatisfy({ occupied & (1 << UInt64($0)) == 0 }),
               !path.contains(where: { isAttacked($0, by: sideToMove.opposite) }) {
                moves.append(Move(from: Square(index: entry.king), to: Square(index: entry.king + 2 * step)))
            }
        }
        return moves
    }
}
