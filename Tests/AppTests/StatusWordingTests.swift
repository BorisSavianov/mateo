import ChessCore
import Testing
@testable import MateoTest

@Suite struct StatusWordingTests {
    static func game(_ moves: String = "", from fen: String? = nil) throws -> Game {
        var game = Game(start: try fen.map { try Position(fen: $0) } ?? .start)
        for move in moves.split(separator: " ") { try game.play(Move(uci: move)!) }
        return game
    }

    static func status(_ side: Side, _ game: Game, _ last: String? = nil) -> String {
        StatusWording.status(for: side, in: game, lastMove: last)
    }

    @Test func atTheStart() throws {
        #expect(Self.status(.white, try Self.game()) == "To move")
        #expect(Self.status(.black, try Self.game()) == "")
    }

    @Test func afterAMove() throws {
        let game = try Self.game("g1f3")
        #expect(Self.status(.black, game, "Knight to f3") == "To move")
        #expect(Self.status(.white, game, "Knight to f3") == "Knight to f3")
    }

    @Test func whoIsAhead() throws {
        let pawnUp = try Self.game("e2e4 d7d5 e4d5")
        #expect(Self.status(.white, pawnUp, "Pawn takes d5") == "Pawn takes d5, a pawn ahead")
        #expect(Self.status(.black, pawnUp, "Pawn takes d5") == "To move")
        let rookUp = try Self.game(from: "4k3/8/8/8/8/8/8/R3K3 b - - 0 1")
        #expect(Self.status(.white, rookUp) == "5 points ahead")
    }

    @Test func check() throws {
        #expect(Self.status(.black, try Self.game("a1a8", from: "4k3/8/8/8/8/8/8/R3K3 w - - 0 1")) == "In check")
    }

    @Test func checkmate() throws {
        let game = try Self.game("f2f3 e7e5 g2g4 d8h4")
        #expect(Self.status(.black, game) == "Wins by checkmate")
        #expect(Self.status(.white, game) == "Checkmated")
    }

    @Test func draws() throws {
        let stalemate = try Self.game("c7b6", from: "k7/2Q5/8/8/8/8/8/6K1 w - - 0 1")
        #expect(Self.status(.white, stalemate) == "Draw by stalemate")
        #expect(Self.status(.black, stalemate) == "Draw by stalemate")
        let fifty = try Self.game("a1a2", from: "4k3/8/8/8/8/8/8/R3K3 w - - 99 80")
        #expect(Self.status(.white, fifty) == "Draw by the fifty-move rule")
    }
}
