import ChessCore
import Testing

@testable import Review

/// The table of data reference, section 15: every row with a position where it applies and ones where it must not.
/// The side to move wins the material, and each case also runs with the colours swapped.
@Suite struct TacticTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let fen, line: String
        let pattern: Reason.Pattern?
        /// The numbered squares, in order.
        let squares: [String]
        /// Points the other side already won with the move before this line.
        var behind = 0

        init(_ description: String, _ fen: String, _ line: String, _ pattern: Reason.Pattern?, _ squares: [String] = [],
             behind: Int = 0) {
            testDescription = description
            self.fen = fen
            self.line = line
            self.pattern = pattern
            self.squares = squares
            self.behind = behind
        }
    }

    static let cases: [Case] = [
        // Promotion
        Case("a pawn promotes", "4k3/1P6/8/8/8/8/8/4K3 w - - 0 1", "b7b8q", .promotion, ["b7", "b8"]),
        Case("a pawn only advances", "4k3/8/1P6/8/8/8/8/4K3 w - - 0 1", "b6b7 e8e7", nil),

        // Left unprotected
        Case("nothing protects the knight", "4k3/8/8/3n4/2B5/8/8/4K3 w - - 0 1", "c4d5 e8e7",
             .leftUnprotected, ["d5", "c4"]),
        Case("a protected knight for a bishop is a fair trade", "4k3/8/4p3/3n4/2B5/8/8/4K3 w - - 0 1", "c4d5 e6d5", nil),
        Case("protected from behind the taker is still protected", "4k3/8/8/3n4/4P3/5b2/8/6K1 w - - 0 1", "e4d5 f3d5",
             .cheaperPiece, ["d5", "e4"]),

        // Taken by a cheaper piece
        Case("a bishop takes a rook", "4k3/8/4p3/3r4/2B5/8/8/4K3 w - - 0 1", "c4d5 e6d5", .cheaperPiece, ["d5", "c4"]),
        Case("a rook takes a rook", "4k3/8/4p3/3r4/8/8/8/3RK3 w - - 0 1", "d1d5 e6d5", nil),

        // Attacked more often than protected
        Case("two attackers and one protector", "4k3/8/4p3/3n4/8/1BN5/8/4K3 w - - 0 1", "c3d5 e8f8",
             .attackedMore, ["d5", "c3"]),
        Case("one attacker and one protector", "4k3/8/4p3/3n4/8/2N5/8/4K3 w - - 0 1", "c3d5 e6d5", nil),

        // Its protector is pinned
        Case("the protecting pawn is pinned to its king", "4k3/8/2p5/1B1n4/8/2N5/8/4K3 w - - 0 1", "c3d5 e8f7",
             .pinnedProtector, ["d5", "c6", "b5"]),
        Case("the protecting pawn is free", "4k3/8/2p5/3n4/8/2N5/8/4K3 w - - 0 1", "c3d5 c6d5", nil),
        Case("a pawn in front of its queen may still take back", "4k3/3q4/2p5/1B1n4/8/2N5/8/4K3 w - - 0 1",
             "c3d5 c6d5", nil),

        // Double check
        Case("knight and rook both give check", "4k3/3q4/8/8/4N3/8/8/4R1K1 w - - 0 1", "e4f6 e8f8 f6d7 f8g7",
             .doubleCheck, ["f6", "e1", "d7"]),

        // Fork
        Case("the knight attacks king and rook", "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", "b5c7 e8d7 c7a8 d7c6",
             .fork, ["c7", "e8", "a8"]),
        Case("the knight attacks only the rook", "r7/7k/8/1N6/8/8/8/4K3 w - - 0 1", "b5c7 h7g7 c7a8 g7f6", nil),
        Case("two pawns are not targets", "4k3/8/1p3p2/8/8/2N5/8/4K3 w - - 0 1", "c3d5 e8d7 d5b6 d7d6", nil),
        Case("a fork, but something else falls while the check is answered", "r3k3/8/7b/1N6/8/8/8/4K2R w - - 0 1",
             "b5c7 e8d7 h1h6 d7d8", .checkWinsTime, ["c7", "h6"]),

        // Discovered check
        Case("the knight uncovers the rook", "4k3/3q4/8/8/4N3/8/8/4R1K1 w - - 0 1", "e4c5 e8f8 c5d7 f8g7",
             .discoveredCheck, ["e4", "e1", "d7"]),
        Case("no line is opened", "4k3/3q4/8/8/4N3/8/8/R5K1 w - - 0 1", "e4c5 e8f8 c5d7 f8g7", nil),

        // Discovered attack
        Case("the knight uncovers the rook on the queen", "3q3k/8/8/8/3N4/8/8/3RK3 w - - 0 1", "d4f5 h8g8 d1d8 g8h7",
             .discoveredAttack, ["d4", "d1", "d8"]),
        Case("the rook's line was open already", "3q3k/8/8/8/8/8/8/1N1RK3 w - - 0 1", "b1c3 h8g8 d1d8 g8g7", nil),

        // Skewer
        Case("the queen steps aside and the rook falls", "4r2k/8/8/4q3/8/8/8/R5K1 w - - 0 1", "a1e1 e5d6 e1e8 h8g7",
             .skewer, ["e1", "e5", "e8"]),
        Case("a bishop in front is worth less than the rook behind", "4r2k/8/8/4b3/8/8/8/R5K1 w - - 0 1",
             "a1e1 e5d6 e1e8 h8g7", nil),

        // Protector removed
        Case("the knight that protected the bishop goes", "6k1/6p1/5n2/3b2B1/8/8/8/3R2K1 w - - 0 1",
             "g5f6 g7f6 d1d5 g8g7", .protectorRemoved, ["f6", "d5"]),
        Case("a knight that protected nothing goes", "6k1/6p1/7n/3b2B1/8/8/8/3R2K1 w - - 0 1",
             "g5h6 g7h6 d1d5 g8g7", nil),

        // Pin
        Case("the knight stands in front of its king", "4k3/7p/2n5/1B6/3P4/8/8/4K3 w - - 0 1", "d4d5 h7h6 d5c6 h6h5",
             .pin, ["c6", "b5", "e8"]),
        Case("the king is not behind the knight", "6k1/7p/2n5/1B6/3P4/8/8/4K3 w - - 0 1", "d4d5 h7h6 d5c6 h6h5", nil),
        // The knight could not move when it was attacked, and that the king steps off the line afterwards changes nothing.
        Case("the king steps off the line too late", "4k3/7p/2n5/1B6/3P4/8/8/4K3 w - - 0 1", "d4d5 e8f7 d5c6 h7h6",
             .pin, ["c6", "b5", "e8"]),
        Case("what stands behind the knight is worth no more", "6k1/3b3p/2n5/1B6/3P4/8/8/4K3 w - - 0 1",
             "d4d5 h7h6 d5c6 h6h5", nil),

        // Trapped piece
        Case("the bishop has no safe square", "4k3/8/8/8/8/1P6/b1P3K1/3R4 w - - 0 1", "d1a1 e8d8 a1a2 d8c7",
             .trappedPiece, ["a2", "a1"]),
        Case("the bishop can take a pawn and live", "4k3/8/8/8/8/1P6/b5K1/3R4 w - - 0 1", "d1a1 e8d8 a1a2 d8c7", nil),

        // Check wins time
        Case("the rook waits while the check is answered", "4k3/8/5r2/3N4/8/8/8/1B2K3 w - - 0 1",
             "b1g6 e8d8 d5f6 d8c7", .checkWinsTime, ["g6", "f6"]),
        Case("without check there is no time won", "4k3/8/5r2/3N4/8/8/8/1B2K3 w - - 0 1", "b1c2 e8d8 d5f6 d8c7", nil),

        // Two threats at once
        Case("the bishop hits the queen while the knight hits the rook", "7k/3q4/5r2/3N4/8/8/8/4KB2 w - - 0 1",
             "f1b5 d7c8 d5f6 h8g7", .twoThreats, ["b5", "d7", "f6"]),
        Case("the bishop threatens nothing", "7k/3q4/5r2/3N4/8/8/8/4KB2 w - - 0 1", "f1e2 d7c8 d5f6 h8g7", nil),

        // The deciding capture
        Case("a recapture is not what decides", "4k3/8/4p3/3n4/2B5/8/8/4K3 w - - 0 1", "c4d5 e8e7", nil, behind: 3),
        Case("an unanswered capture at the end of the line may only be a trade",
             "4k3/8/4p3/3n4/8/1BN5/8/4K3 w - - 0 1", "c3d5 e6d5 b3d5", nil),
        Case("the third move takes, which has no name", "4k3/8/8/3n4/8/2N5/8/4K3 w - - 0 1",
             "e1e2 e8d8 e2d3 d8c8 c3d5 c8b8", nil),
    ]

    @Test(arguments: cases) func white(_ test: Case) throws {
        let found = Tactic.find(in: try Position(fen: test.fen), line: moves(test.line), behind: test.behind)
        #expect(found?.pattern == test.pattern)
        #expect(found?.marks.map(\.square.name) ?? [] == test.squares)
    }

    @Test(arguments: cases) func black(_ test: Case) throws {
        let position = try Position(fen: mirrored(fen: test.fen))
        let found = Tactic.find(in: position, line: moves(mirrored(line: test.line)), behind: test.behind)
        #expect(found?.pattern == test.pattern)
        #expect(found?.marks.map(\.square.name) ?? [] == test.squares.map(mirrored(square:)))
    }

    /// The lines must be playable, or a near miss could pass for the wrong reason.
    @Test(arguments: cases) func isPlayable(_ test: Case) throws {
        var position = try Position(fen: test.fen)
        for move in moves(test.line) {
            try #require(position.legalMoves().contains(move), "\(move.uci) can't be played")
            position = position.applying(move)
        }
    }

    /// Each mark says which piece stands on its square, after how many moves of the line.
    @Test(arguments: cases) func marksNameRealPieces(_ test: Case) throws {
        let start = try Position(fen: test.fen)
        let line = moves(test.line)
        for mark in Tactic.find(in: start, line: line, behind: test.behind)?.marks ?? [] {
            let position = line.prefix(mark.ply).reduce(start) { $0.applying($1) }
            #expect(position.piece(on: mark.square) == mark.piece, "\(mark.square.name) after \(mark.ply)")
        }
    }
}
