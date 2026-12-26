import ChessCore

/// Which pieces see which squares, for the proofs. These are the lines as they look on the board: whether a piece
/// may actually make the capture is `Position.legalMoves`' question. ChessCore keeps its own attack tables to itself.
struct Sight {
    private var pieces: [Piece?]

    init(_ position: Position) {
        pieces = Square.all.map { position.piece(on: $0) }
    }

    subscript(square: Square) -> Piece? { pieces[square.index] }

    mutating func remove(_ square: Square) { pieces[square.index] = nil }

    /// The squares the piece on `from` could take on, up to and including the first piece in each direction.
    func attacks(from: Square) -> [Square] {
        guard let piece = self[from] else { return [] }
        return switch piece.kind {
        case .pawn: steps(from, piece.side == .white ? [(-1, 1), (1, 1)] : [(-1, -1), (1, -1)])
        case .knight: steps(from, [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)])
        case .king: steps(from, Self.straight + Self.diagonal)
        case .bishop: slides(from, Self.diagonal)
        case .rook: slides(from, Self.straight)
        case .queen: slides(from, Self.straight + Self.diagonal)
        }
    }

    /// The squares of `side`'s pieces that attack `square`, lowest first.
    func attackers(of square: Square, by side: Side) -> [Square] {
        Square.all.filter { self[$0]?.side == side && attacks(from: $0).contains(square) }
    }

    /// The enemy piece that holds the piece on `square` in front of its own king, if one does.
    func pinner(of square: Square) -> Square? {
        guard let piece = self[square], piece.kind != .king,
              let king = Square.all.first(where: { self[$0] == Piece(side: piece.side, kind: .king) }),
              let between = Self.between(king, square), between.allSatisfy({ self[$0] == nil }),
              let next = first(beyond: square, from: king), let pinner = self[next], pinner.side != piece.side,
              Self.slides(pinner.kind, along: king, square) else { return nil }
        return next
    }

    /// The first piece behind `square` as seen from `origin`, along their common line.
    func first(beyond square: Square, from origin: Square) -> Square? {
        guard let step = Self.step(from: origin, to: square) else { return nil }
        return ray(square, step).first { self[$0] != nil }
    }

    /// What taking on `square` seems to win for `side`, as a player counts it: every piece that attacks or protects
    /// joins in, pinned or not, the cheapest first, and both sides are free to stop.
    func apparentGain(on square: Square, by side: Side) -> Int {
        guard let victim = self[square],
              let from = attackers(of: square, by: side).min(by: {
                  (Self.weight(self[$0]!.kind), -$0.index) < (Self.weight(self[$1]!.kind), -$1.index)
              }) else { return 0 }
        var next = self
        next.pieces[square.index] = self[from]
        next.pieces[from.index] = nil
        // A king may only take where nothing can take it back.
        if self[from]!.kind == .king, !next.attackers(of: square, by: side.opposite).isEmpty { return 0 }
        return max(0, victim.kind.value - next.apparentGain(on: square, by: side.opposite))
    }

    /// A piece's value when pieces are compared: the king is worth more than anything.
    static func weight(_ kind: PieceKind) -> Int { kind == .king ? 100 : kind.value }

    /// Whether a piece of this kind could look along the line through both squares.
    static func slides(_ kind: PieceKind, along a: Square, _ b: Square) -> Bool {
        let straight = a.file == b.file || a.rank == b.rank
        return switch kind {
        case .queen: true
        case .rook: straight
        case .bishop: !straight
        default: false
        }
    }

    /// The squares strictly between two squares on a common rank, file or diagonal, or nil if they share none.
    static func between(_ a: Square, _ b: Square) -> [Square]? {
        guard let step = step(from: a, to: b) else { return nil }
        var squares: [Square] = []
        var file = a.file + step.0, rank = a.rank + step.1
        while file != b.file || rank != b.rank {
            squares.append(Square(file: file, rank: rank))
            file += step.0
            rank += step.1
        }
        return squares
    }

    private static let straight = [(0, 1), (1, 0), (0, -1), (-1, 0)]
    private static let diagonal = [(1, 1), (-1, 1), (-1, -1), (1, -1)]

    private static func step(from a: Square, to b: Square) -> (Int, Int)? {
        let files = b.file - a.file, ranks = b.rank - a.rank
        guard a != b, files == 0 || ranks == 0 || abs(files) == abs(ranks) else { return nil }
        return (files.signum(), ranks.signum())
    }

    private func steps(_ from: Square, _ steps: [(Int, Int)]) -> [Square] {
        steps.compactMap { step in
            let file = from.file + step.0, rank = from.rank + step.1
            return (0..<8).contains(file) && (0..<8).contains(rank) ? Square(file: file, rank: rank) : nil
        }
    }

    private func ray(_ from: Square, _ step: (Int, Int)) -> [Square] {
        var squares: [Square] = []
        var file = from.file + step.0, rank = from.rank + step.1
        while (0..<8).contains(file), (0..<8).contains(rank) {
            squares.append(Square(file: file, rank: rank))
            file += step.0
            rank += step.1
        }
        return squares
    }

    private func slides(_ from: Square, _ directions: [(Int, Int)]) -> [Square] {
        directions.flatMap { step in
            var seen: [Square] = []
            for square in ray(from, step) {
                seen.append(square)
                if self[square] != nil { break }
            }
            return seen
        }
    }
}
