import ChessCore

/// Why a slip was bad, or why a Brilliant or Strong move was good (data reference, section 15). Only what the board
/// proves: a move without such proof has no reason.
public struct Reason: Sendable, Hashable {
    public enum Claim: Sendable, Hashable {
        /// Slips: the opponent now mates in this many moves, or the player could have.
        case allowsMate(Int), missesMate(Int)
        /// Good moves: the move mates in this many, or the next best move allows the opponent to.
        case forcesMate(Int), avoidsMate(Int)
        /// Slips.
        case loses(Material), misses(Material)
        /// Good moves.
        case wins(Material), saves(Material)
    }

    /// The names of the table, in its order. The first that fits is taken.
    public enum Pattern: Sendable, Hashable, CaseIterable {
        case promotion
        case leftUnprotected, cheaperPiece, attackedMore, pinnedProtector
        case doubleCheck, fork, discoveredCheck, discoveredAttack, skewer, protectorRemoved, pin, trappedPiece,
             checkWinsTime, twoThreats
    }

    /// What changes hands, seen from the side that gains.
    public struct Material: Sendable, Hashable {
        /// The pieces it takes and the pieces it gives for them, the most valuable first. Both are empty where a
        /// pawn promotes, so that the pieces don't say it.
        public var taken, given: [PieceKind]

        public init(taken: [PieceKind] = [], given: [PieceKind] = []) {
            self.taken = taken
            self.given = given
        }
    }

    /// A piece that proves part of the reason. The board numbers the marks in their order, from 1.
    public struct Mark: Sendable, Hashable {
        public enum Role: Sendable, Hashable {
            case taken, taker, protector, pinner, behind, checker, forker, target, opened, slider, front, trapped,
                 attacker, promoting, promoted, mating, mated
        }

        public let role: Role
        public let square: Square
        public let piece: Piece
        /// How many moves of the shown line have been played when the piece stands on the square.
        public let ply: Int
    }

    /// A line of play from the position before the move.
    public struct Line: Sendable, Hashable {
        public let moves: [Move]
        /// The move after which the pieces were counted: the line's last quiet point, or the mate.
        public let counted: Int
        /// What the player who moved has gained or lost by then, in points.
        public let balance: Int
    }

    public let claim: Claim
    public let pattern: Pattern?
    /// The position before the move that the reason is about.
    public let position: Position
    /// The line the marks belong to.
    public let line: Line
    /// The line it is held against. A mate that is allowed or missed needs none.
    public let other: Line?
    /// At most three.
    public let marks: [Mark]
}
