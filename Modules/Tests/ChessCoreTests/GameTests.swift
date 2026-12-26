import ChessCore
import Testing

@Suite struct GameTests {
    static func played(_ moves: String, from fen: String? = nil) throws -> Game {
        var game = Game(start: try fen.map { try Position(fen: $0) } ?? .start)
        for move in moves.split(separator: " ") { try game.play(Move(uci: move)!) }
        return game
    }

    @Test func checkmate() throws {
        #expect(try Self.played("f2f3 e7e5 g2g4 d8h4").outcome == Outcome(.black, .checkmate))
    }

    @Test func stalemate() throws {
        #expect(try Self.played("c7b6", from: "k7/2Q5/8/8/8/8/8/6K1 w - - 0 1").outcome == Outcome(.draw, .stalemate))
    }

    @Test func thirdTimeTheSamePositionIsADraw() throws {
        let shuffle = "g1f3 b8c6 f3g1 c6b8"
        #expect(try Self.played(shuffle).outcome == nil)
        #expect(try Self.played("\(shuffle) g1f3 b8c6 f3g1").outcome == nil)
        #expect(try Self.played("\(shuffle) \(shuffle)").outcome == Outcome(.draw, .repetition))
    }

    @Test func aLostCastlingRightMakesItADifferentPosition() throws {
        // The rooks step out and back. The first position had castling rights, the later ones don't.
        let fen = "r3k3/8/8/8/8/8/8/4K2R w Kq - 0 1"
        let once = "h1h2 a8a7 h2h1 a7a8"
        #expect(try Self.played("\(once) \(once)", from: fen).outcome == nil)
        #expect(try Self.played("\(once) \(once) h1h2 a8a7", from: fen).outcome == Outcome(.draw, .repetition))
    }

    @Test func aPossibleEnPassantMakesItADifferentPosition() throws {
        // After c7c5 White may take en passant; when the same pieces stand again, White no longer may.
        let fen = "4k3/2p5/8/3P4/8/8/8/4K3 b - - 0 1"
        let back = "e1d1 e8d8 d1e1 d8e8"
        #expect(try Self.played("c7c5 \(back) \(back)", from: fen).outcome == nil)
        #expect(try Self.played("c7c5 \(back) \(back) e1d1", from: fen).outcome == Outcome(.draw, .repetition))
    }

    @Test func fiftyMovesWithoutCaptureOrPawnMove() throws {
        let fen = "4k3/8/8/8/8/8/8/R3K3 w - - 99 80"
        #expect(try Self.played("a1a2", from: fen).outcome == Outcome(.draw, .fifty))
    }

    @Test func mateOnTheHundredthHalfMoveCounts() throws {
        #expect(try Self.played("a1a8", from: "4k3/8/4K3/8/8/8/8/R7 w - - 99 80").outcome == Outcome(.white, .checkmate))
    }

    @Test func tooLittleMaterial() throws {
        #expect(try Self.played("e1d2", from: "4k3/8/8/8/8/8/3q4/4K3 w - - 0 1").outcome == Outcome(.draw, .material))
    }

    @Test func aStartThatIsAlreadyOver() throws {
        #expect(try Self.played("", from: "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3").outcome == Outcome(.black, .checkmate))
    }

    @Test func timeRunsOut() throws {
        var normal = Game()
        normal.flag(.white)
        #expect(normal.outcome == Outcome(.black, .time))
        var bareKing = Game(start: try Position(fen: "4k3/8/8/8/8/8/PPPP4/4K3 w - - 0 1"))
        bareKing.flag(.white)
        #expect(bareKing.outcome == Outcome(.draw, .timeMaterial))
    }

    @Test func resigningAndAgreeing() {
        var resigned = Game()
        resigned.resign(.black)
        #expect(resigned.outcome == Outcome(.white, .resignation))
        var drawn = Game()
        drawn.agreeDraw()
        #expect(drawn.outcome == Outcome(.draw, .agreement))
    }

    @Test func nothingHappensAfterTheEnd() throws {
        var game = try Self.played("f2f3 e7e5 g2g4 d8h4")
        #expect(throws: Game.PlayError.over) { try game.play(Move(uci: "a2a3")!) }
        game.resign(.white)
        game.agreeDraw()
        game.flag(.black)
        #expect(game.outcome == Outcome(.black, .checkmate))
        #expect(game.moves.count == 4)
    }

    @Test func illegalMovesAreRefused() {
        var game = Game()
        #expect(throws: Game.PlayError.illegal) { try game.play(Move(uci: "e2e5")!) }
        #expect(game.position == .start && game.moves.isEmpty)
    }

    @Test func capturedPiecesAndMaterial() throws {
        let game = try Self.played("e2e4 d7d5 e4d5 d8d5 b1c3 d5e5 g1e2 e5e2 f1e2")
        #expect(game.captured(by: .white) == [.pawn, .queen])
        #expect(game.captured(by: .black) == [.pawn, .knight])
        #expect(game.position.materialBalance == 6)
    }

    @Test func enPassantAndPromotionCountAsCaptures() throws {
        let game = try Self.played("e5d6 h8g8 d6d7 g8h8 d7c8q", from: "2n4k/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
        #expect(game.captured(by: .white) == [.pawn, .knight])
    }
}
