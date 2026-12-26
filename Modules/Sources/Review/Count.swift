import ChessCore

/// A line's pieces counted at its last quiet point within ten half-moves. A line that never comes to rest has no
/// count, and proves nothing.
struct Count {
    /// The line's legal moves, ten at most.
    let moves: [Move]
    /// The position before each move, and the last one.
    let positions: [Position]
    /// How many moves had been played at the counted point.
    let counted: Int
    /// What the side that moves first has gained or lost by then, in points.
    let balance: Int

    init?(_ start: Position, _ line: [Move]) {
        var positions = [start]
        var moves: [Move] = []
        var counted: Int?
        for move in line.prefix(10) {
            let position = positions[moves.count]
            guard position.legalMoves().contains(move) else { break }
            let next = position.applying(move)
            positions.append(next)
            moves.append(move)
            if next.legalMoves().isEmpty {
                // The game is over, so nothing more can change.
                counted = moves.count
                break
            }
            // One move alone doesn't yet show the answer to it.
            if moves.count >= 2, Self.isQuiet(next) { counted = moves.count }
        }
        guard let counted else { return nil }
        self.moves = moves
        self.positions = positions
        self.counted = counted
        balance = positions[counted].balance(of: start.sideToMove) - start.balance(of: start.sideToMove)
    }

    /// Nobody is in check, and no capture wins anything.
    static func isQuiet(_ position: Position) -> Bool {
        guard !position.isCheck else { return false }
        return position.legalMoves().allSatisfy { move in
            guard let square = position.capturedSquare(by: move) else { return true }
            let taken = position.piece(on: square)!.kind.value
            let promoted = move.promotion.map { $0.value - PieceKind.pawn.value } ?? 0
            return taken + promoted <= Exchange.gain(on: move.to, in: position.applying(move))
        }
    }

    var line: Reason.Line { Reason.Line(moves: moves, counted: counted, balance: balance) }

    /// The pieces `side` takes and gives up by the counted point.
    func material(gainedBy side: Side) -> Reason.Material {
        let start = Self.pieces(positions[0]), end = Self.pieces(positions[counted])
        return Self.material(taken: start[side.opposite.order].subtracting(end[side.opposite.order]),
                             given: start[side.order].subtracting(end[side.order]),
                             promotes: moves[..<counted].contains { $0.promotion != nil })
    }

    /// What `side` keeps after its move that the other line would have cost it. A piece is named only if the move's
    /// line gives up nothing: a piece that is traded instead of lost has not been saved.
    static func saved(by mine: Count, over other: Count, side: Side) -> Reason.Material {
        let keeps = pieces(mine.positions[0])[side.order].sorted() == pieces(mine.positions[mine.counted])[side.order].sorted()
        let cost = other.material(gainedBy: side.opposite)
        return keeps && cost.given.isEmpty ? cost : Reason.Material()
    }

    /// The captures by `side` that take the named pieces, the last of each kind, or the most valuable where none are
    /// named. Three at most, in the order they happen.
    func captures(by side: Side, naming kinds: [PieceKind]) -> [Reason.Mark] {
        var marks = (0..<counted).compactMap { index -> Reason.Mark? in
            let position = positions[index]
            guard position.sideToMove == side, let square = position.capturedSquare(by: moves[index]) else {
                return nil
            }
            return Reason.Mark(role: .taken, square: square, piece: position.piece(on: square)!, ply: index)
        }
        if !kinds.isEmpty {
            var named: [Reason.Mark] = []
            for kind in kinds {
                if let index = marks.lastIndex(where: { $0.piece.kind == kind }) {
                    named.append(marks.remove(at: index))
                }
            }
            marks = named
        }
        let largest = marks.sorted { ($0.piece.kind.value, $1.ply) > ($1.piece.kind.value, $0.ply) }.prefix(3)
        return largest.sorted { $0.ply < $1.ply }
    }

    /// Each side's pieces but its king, White's first.
    private static func pieces(_ position: Position) -> [[PieceKind]] {
        var pieces: [[PieceKind]] = [[], []]
        for square in Square.all {
            guard let piece = position.piece(on: square), piece.kind != .king else { continue }
            pieces[piece.side.order].append(piece.kind)
        }
        return pieces
    }

    /// Pieces of the same kind on both sides cancel out, and so do a bishop and a knight, which count the same.
    private static func material(taken: [PieceKind], given: [PieceKind], promotes: Bool) -> Reason.Material {
        // A promotion changes which pieces there are, so their names would not add up.
        guard !promotes else { return Reason.Material() }
        var taken = taken, given = given
        for (one, other) in [(PieceKind.queen, PieceKind.queen), (.rook, .rook), (.bishop, .bishop),
                             (.knight, .knight), (.pawn, .pawn), (.bishop, .knight), (.knight, .bishop)] {
            while let a = taken.firstIndex(of: one), let b = given.firstIndex(of: other) {
                taken.remove(at: a)
                given.remove(at: b)
            }
        }
        return Reason.Material(taken: taken.sorted(by: >), given: given.sorted(by: >))
    }
}

extension Side {
    var order: Int { self == .white ? 0 : 1 }
}

extension [PieceKind] {
    /// What is left once each piece in `other` has been taken out once.
    func subtracting(_ other: [PieceKind]) -> [PieceKind] {
        var rest = self
        for kind in other {
            if let index = rest.firstIndex(of: kind) { rest.remove(at: index) }
        }
        return rest
    }
}
