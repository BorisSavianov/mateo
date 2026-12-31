import ChessCore

/// One sitting at one puzzle: your moves against the stored line, with its replies. Only the stored move
/// is right, or any move that mates at once.
public struct PuzzleSolving: Sendable {
    /// What the attempt records as `ok` and `wrong`.
    public struct Verdict: Sendable, Hashable {
        public let solved: Bool
        /// The first wrong move. Nil if solved, or if the solution was shown without one.
        public let wrong: String?
    }

    public enum Answer: Sendable, Hashable {
        /// Right, and the reply is already on the board.
        case right(reply: Move)
        case solved
        /// Not the move. The board stays as it was, and you can try again.
        case wrong
        /// Not a legal move, or the puzzle is over. It counts for nothing.
        case ignored
    }

    public enum Invalid: Error { case position, line }

    /// The position to show first, before the opponent's opening move if there is one.
    public let start: Position
    /// The opponent's move that sets up a puzzle of the collection. Yours from your own games have none.
    public let opening: Move?
    public private(set) var position: Position
    /// Set once, at the first wrong move, when the solution is shown, or when solved, whichever comes
    /// first: that is when the attempt is written. It stays nil if you leave without any of them.
    public private(set) var verdict: Verdict?
    public private(set) var isOver = false
    /// The moves still to come, yours first.
    private var line: ArraySlice<Move>

    /// `line` is the stored moves, such as `e8e2 d1d8 e2e8 d8e8`. It is played through first, so that a
    /// damaged puzzle is refused here and not halfway.
    public init(fen: String, line text: String, opponentMovesFirst: Bool) throws(Invalid) {
        guard let start = try? Position(fen: fen) else { throw .position }
        var moves: [Move] = []
        var position = start
        for word in text.split(separator: " ") {
            guard let move = Move(uci: word), position.legalMoves().contains(move) else { throw .line }
            position = position.applying(move)
            moves.append(move)
        }
        // Yours is the first move after the opening one, and the last.
        let opening = opponentMovesFirst ? moves.first : nil
        let line = moves.dropFirst(opponentMovesFirst ? 1 : 0)
        guard line.count % 2 == 1 else { throw .line }
        self.start = start
        self.opening = opening
        self.position = opening.map(start.applying) ?? start
        self.line = line
    }

    /// The moves still to come, yours first.
    public var rest: [Move] { Array(line) }

    /// You asked for help with it. It counts as missed, and you can go on.
    public mutating func noteHint() {
        if !isOver { decide(Verdict(solved: false, wrong: nil)) }
    }

    public mutating func play(_ move: Move) -> Answer {
        guard !isOver, position.legalMoves().contains(move) else { return .ignored }
        let next = position.applying(move)
        let mates = next.isCheck && next.legalMoves().isEmpty
        guard mates || move == line.first else {
            decide(Verdict(solved: false, wrong: move.uci))
            return .wrong
        }
        position = next
        line.removeFirst()
        guard !mates, let reply = line.popFirst() else {
            line = []
            isOver = true
            decide(Verdict(solved: true, wrong: nil))
            return .solved
        }
        position = position.applying(reply)
        return .right(reply: reply)
    }

    /// Ends the puzzle and returns the moves that were left, to be played from `position`.
    public mutating func showSolution() -> [Move] {
        let rest = Array(line)
        line = []
        isOver = true
        decide(Verdict(solved: false, wrong: nil))
        return rest
    }

    private mutating func decide(_ outcome: Verdict) {
        if verdict == nil { verdict = outcome }
    }
}
