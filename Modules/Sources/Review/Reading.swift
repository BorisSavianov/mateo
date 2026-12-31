import ChessCore

/// What a quiet position and the engine's best lines say: the facts that matter, whether the good moves are piece
/// or pawn moves, and what the best line does. Nothing here is advice the lines don't follow.
public struct Reading: Sendable, Hashable {
    public enum State: Sendable, Hashable {
        /// Something is forced, so it isn't the time for plans.
        case tactics
        case opening
        case read
    }

    public enum Moves: Sendable, Hashable { case pieces, pawns, either }

    public enum Deed: Sendable, Hashable {
        case bringsOut(PieceKind, from: Square)
        case takesFile(Int)
        case breaks(Move)
        case pushesPasser(Square)
        case gainsSpace
        case trades(PieceKind, PieceKind)
        case kingComes
        case closesIn
    }

    public let state: State
    public let position: Position
    public let side: Side
    /// Three at most, those the deeds use first. None unless the position is read.
    public private(set) var facts: [Fact]
    /// What kind the good moves are.
    public let moves: Moves?
    /// How many of the engine's lines are good.
    public let goodMoves: Int
    /// The kind of the move played, only where the good moves are all of the other kind.
    public let played: Moves?
    /// Two at most, in the order of the line.
    public let deeds: [Deed]
    /// The best line, five half-moves at most.
    public let line: [Move]

    /// As it's told before you have answered: the facts the line makes most of don't come first, which would point to the move.
    public var beforeAnswer: Reading {
        var reading = self
        if state == .read { reading.facts = Self.facts(of: position, deeds: []) }
        return reading
    }

    /// A move is good when it gives away less than this of the winning chance (data reference, section 14).
    static let allowance = 5.0

    /// `lines` are the engine's from `position`, best first. Without any, only the facts can be told.
    public init(_ position: Position, lines: [ScoredLine], played: Move? = nil, inOpeningList: Bool = false) {
        self.position = position
        side = position.sideToMove
        let best = lines.first
        let state: State = inOpeningList ? .opening : Self.isQuiet(position, best) ? .read : .tactics
        self.state = state
        guard state == .read else {
            facts = []
            moves = nil
            goodMoves = 0
            self.played = nil
            deeds = []
            line = []
            return
        }
        let line = best.map { Self.playable($0.moves, from: position) } ?? []
        self.line = Array(line.prefix(5))
        let good = Self.good(lines, in: position)
        goodMoves = good.count
        let kinds = Set(good.map { Self.kind(of: $0, in: position) })
        let kind = kinds.count > 1 ? .either : kinds.first
        moves = kind
        self.played = played.flatMap { move in
            guard let kind, kind != .either, position.legalMoves().contains(move) else { return nil }
            let own = Self.kind(of: move, in: position)
            return own == kind ? nil : own
        }
        let deeds = Self.deeds(of: line, from: position)
        self.deeds = deeds
        facts = Self.facts(of: position, deeds: deeds)
    }

    /// Nobody is in check, and the best line mates nobody, wins or gives up nothing and shows no tactic.
    private static func isQuiet(_ position: Position, _ best: ScoredLine?) -> Bool {
        guard !position.isCheck else { return false }
        guard let best else { return true }
        if case .mate = best.score { return false }
        guard Idea(position, line: best.moves) == .quiet, let count = Count(position, best.moves) else { return false }
        return count.balance == 0
    }

    private static func playable(_ line: [Move], from start: Position) -> [Move] {
        var position = start
        return Array(line.prefix { move in
            guard position.legalMoves().contains(move) else { return false }
            position = position.applying(move)
            return true
        })
    }

    private static func kind(of move: Move, in position: Position) -> Moves {
        position.piece(on: move.from)?.kind == .pawn ? .pawns : .pieces
    }

    /// The first move of every line that is as good as the best.
    private static func good(_ lines: [ScoredLine], in position: Position) -> [Move] {
        let side = position.sideToMove, legal = position.legalMoves()
        guard let best = lines.first?.score.winningChance(for: side) else { return [] }
        return lines.compactMap { line in
            guard best - line.score.winningChance(for: side) < allowance, let first = line.moves.first,
                  legal.contains(first) else { return nil }
            return first
        }
    }

    // MARK: What the line does

    /// From the side's own first three moves of the line, each kind of deed once.
    private static func deeds(of line: [Move], from start: Position) -> [Deed] {
        let root = Fact.Board(start)
        var position = start, moved: Set<Square> = [], found: [Deed] = []
        /// Where the move before this one took something.
        var taken: Square?
        for (ply, move) in line.prefix(5).enumerated() {
            if ply.isMultiple(of: 2) {
                let reply = line.indices.contains(ply + 1) ? line[ply + 1] : nil
                let fromHome = !moved.contains(move.from) && root.isIdle(move.from) && root.isHome(move.from)
                for deed in Self.deeds(of: move, in: position, reply: reply, fromHome: fromHome, takesBack: taken == move.to)
                where !found.contains(where: { $0.name == deed.name }) {
                    found.append(deed)
                }
                moved.formUnion([move.from, move.to])
            }
            taken = position.capturedSquare(by: move) == nil ? nil : move.to
            position = position.applying(move)
        }
        return Array(found.prefix(2))
    }

    private static func deeds(of move: Move, in position: Position, reply: Move?, fromHome: Bool, takesBack: Bool) -> [Deed] {
        let board = Fact.Board(position), side = position.sideToMove
        guard let piece = position.piece(on: move.from) else { return [] }
        let after = position.applying(move)
        let taken = position.capturedSquare(by: move).flatMap { position.piece(on: $0) }
        var deeds: [Deed] = []
        if fromHome, taken == nil { deeds.append(.bringsOut(piece.kind, from: move.from)) }
        if piece.kind == .rook, taken == nil, board.rank(move.to, side) == 0, move.to.file != move.from.file,
           !board.pawns(side).contains(where: { $0.file == move.to.file }) {
            deeds.append(.takesFile(move.to.file))
        }
        if piece.kind == .pawn, taken == nil {
            if board.breaks.contains(move) {
                deeds.append(.breaks(move))
            } else if board.isPassed(move.from, side) {
                deeds.append(.pushesPasser(move.to))
            } else if board.rank(move.to, side) >= 3 {
                deeds.append(.gainsSpace)
            }
        }
        if let taken, !takesBack, taken.kind != .pawn, piece.kind != .king, Self.isAnEvenTrade(piece.kind, taken.kind),
           let reply, reply.to == move.to {
            deeds.append(.trades(piece.kind, taken.kind))
        }
        if piece.kind == .king, board.isEndgame, fromCentre(move.to) < fromCentre(move.from) {
            deeds.append(.kingComes)
        }
        if [.knight, .bishop, .rook, .queen].contains(piece.kind) {
            let king = position.kingSquare(of: side.opposite)
            func aims(_ position: Position, from square: Square) -> Bool {
                Sight(position).attacks(from: square).contains { board.distance($0, king) == 1 }
            }
            if !aims(position, from: move.from), aims(after, from: move.to) { deeds.append(.closesIn) }
        }
        return deeds
    }

    private static func isAnEvenTrade(_ a: PieceKind, _ b: PieceKind) -> Bool {
        a.value == b.value
    }

    private static func fromCentre(_ square: Square) -> Int {
        max(abs(2 * square.file - 7), abs(2 * square.rank - 7))
    }

    // MARK: The facts that matter

    private static func facts(of position: Position, deeds: [Deed]) -> [Fact] {
        let all = Fact.all(in: position), side = position.sideToMove
        func isUsed(_ fact: Fact) -> Bool {
            deeds.contains { deed in
                switch deed {
                case .bringsOut(_, let from): fact.kind == .idle && fact.square == from
                case .takesFile(let file): [.openFile, .halfOpenFile].contains(fact.kind) && fact.square.file == file
                case .breaks(let move): fact.kind == .pawnBreak && fact.square == move.to
                case .pushesPasser(let square): fact.kind == .passedPawn && fact.side == side && fact.square.file == square.file
                case .gainsSpace: fact.kind == .space
                case .kingComes: fact.kind == .homeKing
                case .closesIn: fact.kind == .bareKing && fact.side != side
                case .trades: false
                }
            }
        }
        // One more piece that is doing nothing is enough, a knight or bishop before a rook or queen.
        let rest = all.filter { !isUsed($0) }
        let idle = rest.filter { $0.kind == .idle }
        let minor = idle.first { [.knight, .bishop].contains(position.piece(on: $0.square)?.kind) }
        let one = minor ?? idle.first
        return Array((all.filter(isUsed) + rest.filter { $0.kind != .idle || $0 == one }).prefix(3))
    }
}

extension Reading.Deed {
    /// The kind of deed, whatever it is done with.
    var name: String {
        switch self {
        case .bringsOut: "bringsOut"
        case .takesFile: "takesFile"
        case .breaks: "breaks"
        case .pushesPasser: "pushesPasser"
        case .gainsSpace: "gainsSpace"
        case .trades: "trades"
        case .kingComes: "kingComes"
        case .closesIn: "closesIn"
        }
    }
}
