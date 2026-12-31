import ChessCore

/// Something that is true of a position, as a player would point to it. Each is defined so that the board alone
/// decides it, seen from the side to move.
public struct Fact: Sendable, Hashable {
    /// In the order of their importance.
    public enum Kind: String, Sendable, CaseIterable {
        case bareKing, passedPawn, idle, openFile, halfOpenFile, isolatedPawn, doubledPawn, outpost, pawnBreak, space,
             bishopPair, homeKing
    }

    public let kind: Kind
    /// Whose pawn, piece or king it is. For files, outposts, breaks and space, who can use it.
    public let side: Side
    /// Where the board's number goes.
    public let square: Square

    public init(kind: Kind, side: Side, square: Square) {
        self.kind = kind
        self.side = side
        self.square = square
    }

    /// Everything true of the position, the most important kind first and then by square. Weak and passed pawns and
    /// bare kings are told of both sides, everything else of the side to move.
    public static func all(in position: Position) -> [Fact] {
        let board = Board(position)
        return Kind.allCases.flatMap { kind in
            board.squares(kind).sorted { $0.square.index < $1.square.index }.map {
                Fact(kind: kind, side: $0.side, square: $0.square)
            }
        }
    }
}

extension Fact {
    /// How many more squares in the other half count as having more space.
    static let spaceMargin = 6

    /// A position as the facts look at it.
    struct Board {
        let position: Position
        let sight: Sight
        let us: Side
        var them: Side { us.opposite }

        init(_ position: Position) {
            self.position = position
            sight = Sight(position)
            us = position.sideToMove
        }

        func squares(_ kind: Kind) -> [(side: Side, square: Square)] {
            func ours(_ squares: [Square]) -> [(Side, Square)] { squares.map { (us, $0) } }
            func both(_ find: (Side) -> [Square]) -> [(Side, Square)] {
                [us, them].flatMap { side in find(side).map { (side, $0) } }
            }
            return switch kind {
            case .bareKing: both { isBare($0) ? [position.kingSquare(of: $0)] : [] }
            case .passedPawn: both { side in pawns(side).filter { isPassed($0, side) } }
            case .idle: ours(Square.all.filter(isIdle))
            case .openFile: ours(files { theirs in !theirs })
            case .halfOpenFile: ours(files { theirs in theirs })
            case .isolatedPawn: both { side in pawns(side).filter { isIsolated($0, side) } }
            case .doubledPawn: both(doubled)
            case .outpost: ours(outpost.map { [$0] } ?? [])
            case .pawnBreak: ours(breaks.map(\.to))
            case .space: ours(hasSpace ? [mostAdvanced].compactMap { $0 } : [])
            case .bishopPair: ours(bishopPair.map { [$0] } ?? [])
            case .homeKing: ours(isHomeInAnEndgame ? [position.kingSquare(of: us)] : [])
            }
        }

        // MARK: Geometry

        /// The rank as `side` counts it, its own back rank first.
        func rank(_ square: Square, _ side: Side) -> Int { side == .white ? square.rank : 7 - square.rank }

        func distance(_ a: Square, _ b: Square) -> Int { max(abs(a.file - b.file), abs(a.rank - b.rank)) }

        func pieces(_ side: Side, _ kinds: [PieceKind]) -> [Square] {
            Square.all.filter { sight[$0].map { $0.side == side && kinds.contains($0.kind) } ?? false }
        }

        func pawns(_ side: Side) -> [Square] { pieces(side, [.pawn]) }

        // MARK: Pieces

        /// A knight, bishop, rook or queen on its starting square, or with no move that doesn't lose material.
        func isIdle(_ square: Square) -> Bool {
            guard let piece = sight[square], piece.side == us, piece.kind != .pawn, piece.kind != .king else { return false }
            if isHome(square) { return true }
            return !position.legalMoves().contains { move in
                move.from == square && !loses(move)
            }
        }

        /// Whether the piece stands where one of its kind begins the game.
        func isHome(_ square: Square) -> Bool {
            guard let piece = sight[square], rank(square, piece.side) == 0 else { return false }
            let files: [Int] = switch piece.kind {
            case .knight: [1, 6]
            case .bishop: [2, 5]
            case .rook: [0, 7]
            case .queen: [3]
            default: []
            }
            return files.contains(square.file)
        }

        /// Whether the opponent wins more by taking on the landing square than the move itself took.
        func loses(_ move: Move) -> Bool {
            let taken = position.capturedSquare(by: move).flatMap { position.piece(on: $0) }?.kind.value ?? 0
            return Exchange.gain(on: move.to, in: position.applying(move)) > taken
        }

        /// The back-rank square of each file without a pawn of ours, with or without one of theirs.
        private func files(_ wanted: (_ theirPawn: Bool) -> Bool) -> [Square] {
            guard !pieces(us, [.rook, .queen]).isEmpty else { return [] }
            let ours = Set(pawns(us).map(\.file)), theirs = Set(pawns(them).map(\.file))
            return (0..<8).filter { !ours.contains($0) && wanted(theirs.contains($0)) }
                .map { Square(file: $0, rank: us == .white ? 0 : 7) }
        }

        // MARK: Pawns

        func isPassed(_ pawn: Square, _ side: Side) -> Bool {
            !pawns(side.opposite).contains { abs($0.file - pawn.file) <= 1 && rank($0, side) > rank(pawn, side) }
                // Of two on a file, only the front one gets through.
                && !pawns(side).contains { $0.file == pawn.file && rank($0, side) > rank(pawn, side) }
        }

        func isIsolated(_ pawn: Square, _ side: Side) -> Bool {
            !pawns(side).contains { abs($0.file - pawn.file) == 1 }
        }

        /// The front pawn of each file that holds two or more.
        private func doubled(_ side: Side) -> [Square] {
            Dictionary(grouping: pawns(side), by: \.file).values.compactMap { file in
                file.count > 1 ? file.max { rank($0, side) < rank($1, side) } : nil
            }
        }

        /// Pawn moves, not captures, that attack an enemy pawn and can't simply be won.
        var breaks: [Move] {
            position.legalMoves().filter { move in
                guard sight[move.from]?.kind == .pawn, move.from.file == move.to.file, move.promotion == nil else { return false }
                var after = sight
                after.remove(move.from)
                let step = us == .white ? 1 : -1
                let attacked = [-1, 1].compactMap { side -> Square? in
                    let file = move.to.file + side, rank = move.to.rank + step
                    return (0..<8).contains(file) && (0..<8).contains(rank) ? Square(file: file, rank: rank) : nil
                }
                return attacked.contains { after[$0] == Piece(side: them, kind: .pawn) }
                    && Exchange.gain(on: move.to, in: position.applying(move)) == 0
            }
        }

        // MARK: The whole board

        /// The most central square in the other half that a pawn of ours protects and no pawn of theirs can ever attack.
        private var outpost: Square? {
            Square.all.filter { square in
                guard rank(square, us) >= 4, sight[square]?.side != them,
                      sight[square]?.kind != .pawn,
                      sight.attackers(of: square, by: us).contains(where: { sight[$0]?.kind == .pawn }) else { return false }
                return !pawns(them).contains { abs($0.file - square.file) == 1 && rank($0, us) > rank(square, us) }
            }
            .min { centrality($0) < centrality($1) }
        }

        /// Smaller nearer the middle. Ties go to the lower square.
        private func centrality(_ square: Square) -> Int {
            (abs(2 * square.file - 7) + abs(2 * square.rank - 7)) * 64 + square.index
        }

        /// The squares in the other half that `side` attacks with anything.
        private func reach(_ side: Side) -> Int {
            var seen: Set<Square> = []
            for square in Square.all where sight[square]?.side == side {
                seen.formUnion(sight.attacks(from: square).filter { rank($0, side) >= 4 })
            }
            return seen.count
        }

        /// Activity alone isn't space: more of our pawns than theirs have reached their fourth rank, and none of theirs
        /// is in our half.
        private var hasSpace: Bool {
            func forward(_ side: Side) -> Int { pawns(side).filter { rank($0, side) >= 3 }.count }
            guard forward(us) > forward(them), !pawns(them).contains(where: { rank($0, us) <= 3 }) else { return false }
            return reach(us) - reach(them) >= Fact.spaceMargin
        }

        private var mostAdvanced: Square? {
            pawns(us).min { (-rank($0, us), $0.index) < (-rank($1, us), $1.index) }
        }

        private var bishopPair: Square? {
            let ours = pieces(us, [.bishop])
            guard Set(ours.map(\.isDark)).count == 2, Set(pieces(them, [.bishop]).map(\.isDark)).count < 2 else { return nil }
            return ours.first
        }

        /// Pawns missing in front of the king, and more of their pieces aiming at it than ours near it.
        func isBare(_ side: Side) -> Bool {
            let king = position.kingSquare(of: side)
            guard rank(king, side) <= 1 else { return false }
            // Beside the king or up to two ranks ahead.
            let cover = pawns(side).filter {
                abs($0.file - king.file) <= 1 && (0...2).contains(rank($0, side) - rank(king, side))
            }
            guard cover.count < 2 else { return false }
            let next = Square.all.filter { distance($0, king) == 1 }
            let officers: [PieceKind] = [.knight, .bishop, .rook, .queen]
            let attackers = pieces(side.opposite, officers).filter { from in
                sight.attacks(from: from).contains { next.contains($0) }
            }
            let defenders = pieces(side, officers).filter { distance($0, king) <= 2 }
            return attackers.count > defenders.count
        }

        /// No queens, and at most two other pieces a side.
        var isEndgame: Bool {
            pieces(.white, [.queen]).isEmpty && pieces(.black, [.queen]).isEmpty
                && [Side.white, .black].allSatisfy { pieces($0, [.knight, .bishop, .rook]).count <= 2 }
        }

        private var isHomeInAnEndgame: Bool { isEndgame && rank(position.kingSquare(of: us), us) <= 1 }
    }
}
