import ChessCore
import Testing

@testable import Review

/// Risk: the most the opponent can then win by taking a piece that isn't a pawn, minus what the move itself took.
@Suite struct RiskTests {
    static let cases: [(fen: String, move: String, risk: Int, what: Comment)] = [
        ("4k3/8/8/8/1p6/8/8/1N2K3 w - - 0 1", "b1a3", 3, "a knight left to a pawn"),
        ("4k3/8/8/8/8/2p5/8/1N2K3 w - - 0 1", "b1d2", 2, "a knight for a pawn, the king takes back"),
        ("4k3/8/8/2b5/8/8/1P6/1N2K3 w - - 0 1", "b1c3", 0, "nothing attacks it"),
        ("4k3/8/8/8/1b6/8/1P6/1N2K3 w - - 0 1", "b1c3", 0, "bishop for knight, the pawn takes back"),
        ("4k3/8/8/3q4/8/8/8/R3K3 w - - 0 1", "a1a5", 5, "a rook left to a queen"),
        ("4k3/8/8/3q4/8/8/1P6/R3K3 w - - 0 1", "a1a5", 5, "still nothing defends it"),
        ("4k3/8/8/3q4/1P6/8/8/R3K3 w - - 0 1", "a1a5", 0, "defended: the queen would rather not take"),
        ("4k3/3b4/8/8/8/1P6/8/1r2K3 w - - 0 1", "e1e2", 0, "only a pawn is left to take"),
        ("4k3/8/2p5/3r4/8/8/6B1/4K3 w - - 0 1", "g2d5", -2, "a bishop takes a rook and is taken back"),
        ("4k3/8/8/8/1p6/8/P7/4K3 w - - 0 1", "a2a3", 0, "pawns don't count"),
        ("4k3/8/8/8/3p4/8/4P3/4K3 w - - 0 1", "e2e4", 0, "nor does a capture in passing of a pawn"),
        ("3r2k1/8/8/8/8/8/3R4/3RK3 w - - 0 1", "d2d7", 0, "the rook behind takes back"),
        ("k6r/8/8/8/1b6/8/3R4/4KN2 w - - 0 1", "f1h2", 3, "a pinned rook defends nothing"),
        ("7k/5ppp/8/8/8/8/8/R5K1 w - - 0 1", "a1a8", 0, "a mate can't be answered"),
        ("3qk3/8/8/3p4/4P3/8/8/4K3 w - - 0 1", "e4d5", -1, "the pawn taken counts, the pawn lost does not"),
    ]

    @Test(arguments: cases) func measuresWhatTheMoveLeaves(fen: String, uci: String, risk: Int, what: Comment) throws {
        #expect(Exchange.risk(of: move(uci), in: try Position(fen: fen)) == risk, what)
    }

    @Test func anExchangeStopsWhenGoingOnWouldLose() throws {
        // Black may take the knight with the queen, but then loses the queen to the pawn.
        let position = try Position(fen: "3qk3/8/8/8/3N4/2P5/8/4K3 b - - 0 1")
        #expect(Exchange.gain(on: Square("d4")!, in: position) == 0)
    }

    @Test func aSacrificeNeedsAMoveThatWouldHaveRiskedTwoLess() throws {
        let offered = try Position(fen: "4k3/8/8/8/8/2p5/8/1N2K3 w - - 0 1")
        #expect(Exchange.isSacrifice(move("b1d2"), in: offered))
        #expect(!Exchange.isSacrifice(move("b1a3"), in: offered), "risks nothing")
        // The knight on a1 is lost whatever White does, so letting it go on c2 is no sacrifice.
        let lost = try Position(fen: "7k/6b1/8/8/p7/3p4/8/N6K w - - 0 1")
        #expect(Exchange.risk(of: move("a1c2"), in: lost) == 3)
        #expect(Exchange.risk(of: move("h1g1"), in: lost) == 3)
        #expect(!Exchange.isSacrifice(move("a1c2"), in: lost))
    }
}
