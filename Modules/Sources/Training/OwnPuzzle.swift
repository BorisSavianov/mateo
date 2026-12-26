import ChessCore

/// Which of your slips become puzzles, and how long their line runs (data reference, section 16). The
/// figures are winning chances from 0 to 100 for the side to move, as section 1 defines them.
public enum OwnPuzzle {
    public enum Missed: Sendable, Hashable { case win, save }

    /// How much worse than the best move the second best must be, so that only one move is right.
    private static let gap = 20.0

    /// For a move labelled mistake, blunder or missed win: what it missed, or nil if it makes no puzzle.
    /// `before` is the chance with the best move, `after` with the move played, `second` with the second
    /// best, which is nil if there was only one legal move.
    public static func missed(before: Double, after: Double, second: Double?) -> Missed? {
        guard let second, before - second >= gap else { return nil }
        if before >= 75, after < 75 { return .win }
        if before >= 40, before < 75, after < 25 { return .save }
        return nil
    }

    /// The line of a puzzle, built one search at a time: your best move, the best reply, your next, for as
    /// long as your best move stays far ahead, and for at most three moves of yours.
    public struct Line: Sendable {
        private static let longest = 5

        /// Starts and ends with a move of yours.
        public private(set) var moves: [Move]
        /// The position to search next, for its best move. Nil once the line is finished.
        public private(set) var search: Position?
        private var reply: Move?

        /// `first` is the best move in `position`, which `missed` has already passed.
        public init(from position: Position, first: Move) {
            moves = [first]
            search = Self.ongoing(position.applying(first))
        }

        /// What the search of `search` found: its best move and the chances with it and with the second best.
        /// The chances count only where the move is yours.
        public mutating func found(_ move: Move, best: Double, second: Double?) {
            guard let position = search else { return }
            guard position.legalMoves().contains(move) else {
                search = nil
                return
            }
            let next = position.applying(move)
            if let reply {
                if let second, best - second < OwnPuzzle.gap {
                    search = nil
                    return
                }
                moves += [reply, move]
                self.reply = nil
                search = moves.count < Self.longest ? Self.ongoing(next) : nil
            } else {
                reply = move
                search = Self.ongoing(next)
            }
        }

        private static func ongoing(_ position: Position) -> Position? {
            position.legalMoves().isEmpty ? nil : position
        }
    }
}
