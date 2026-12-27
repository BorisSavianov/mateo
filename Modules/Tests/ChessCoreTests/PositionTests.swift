import ChessCore
import Testing

@Suite struct PositionTests {
    @Test func squareNames() {
        #expect(Square("a1")?.index == 0)
        #expect(Square("h8")?.index == 63)
        #expect(Square("e4")?.name == "e4")
        #expect(Square("i1") == nil && Square("a9") == nil && Square("") == nil && Square("e44") == nil)
        #expect(Square("a1")!.isDark && !Square("h1")!.isDark)
    }

    @Test func movesAsText() {
        #expect(Move(uci: "e2e4")?.uci == "e2e4")
        #expect(Move(uci: "e7e8q")?.promotion == .queen)
        #expect(Move(uci: "e7e8k") == nil && Move(uci: "e2") == nil && Move(uci: "e2e9") == nil)
    }

    @Test func startPosition() {
        #expect(Position.start.fen == "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
        #expect(Position.start.legalMoves().count == 20)
    }

    @Test(arguments: [
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -", FENError.fields),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP w KQkq - 0 1", .ranks),
        ("rnbqkbnr/ppppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", .ranks),
        ("rnbqkbnr/ppppxppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", .piece),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1", .sideToMove),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQxq - 0 1", .castling),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq e4 0 1", .enPassant),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq e6 0 1", .enPassant),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - x 1", .counter),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 0", .counter),
        // Counting on from a huge number would overflow and stop the app.
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 100001 1", .counter),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 100001", .counter),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 9223372036854775807", .counter),
        ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKKNR w - - 0 1", .kings),
        ("8/8/8/8/8/8/8/4K3 w - - 0 1", .kings),
        ("4k2P/8/8/8/8/8/8/4K3 w - - 0 1", .pawnOnEndRank),
        ("4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", .kingCanBeTaken),
    ])
    func impossiblePositionsAreRefused(fen: String, error: FENError) {
        #expect(throws: error) { try Position(fen: fen) }
    }

    @Test func aPastedPositionMayLackItsCountersButMustBePossible() {
        #expect(Position(pasted: " 4k3/8/8/8/8/8/8/4K3 w - -\n")?.fen == "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
        #expect(Position(pasted: "4k3/8/8/8/8/8/8/4K3 w - - 0 100001") == nil)
        #expect(Position(pasted: "4k3/qqqqqqqq/8/8/8/8/8/4K3 w - - 0 1") != nil)
        #expect(Position(pasted: "qqqqkqqq/qqqqqqqq/8/8/8/8/8/4K3 w - - 0 1") == nil)
        #expect(Position(pasted: "a position") == nil)
    }

    @Test func castlingRightsWithoutTheirPiecesAreDropped() throws {
        #expect(try Position(fen: "4k3/8/8/8/8/8/8/4K3 w KQkq - 0 1").fen == "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
    }

    @Test func enPassantIsWrittenOnlyWhenACaptureIsLegal() throws {
        let afterE4 = Position.start.applying(Move(uci: "e2e4")!)
        #expect(afterE4.fen == "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1")
        let capturable = "rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3"
        #expect(try Position(fen: capturable).fen == capturable)
    }
}
