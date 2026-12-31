import ChessCore
@testable import Engines
import Foundation
import Testing

/// Hints, draw offers, resigning and Stockfish as the opponent (data reference, section 13).
@Suite struct JudgementTests {
    @Test func aScoreIsAWinningChance() {
        #expect(SearchResult.Score.centipawns(0).winningChance == 50)
        #expect(abs(SearchResult.Score.centipawns(100).winningChance - 59.10) < 0.01)
        #expect(SearchResult.Score.centipawns(5000).winningChance == SearchResult.Score.centipawns(1000).winningChance)
        #expect(SearchResult.Score.mate(3).winningChance == 100)
        #expect(SearchResult.Score.mate(-2).winningChance == 0)
    }

    @Test(arguments: [
        (53.0, 12, 20, true), (53.1, 12, 20, false), (53, 13, 20, false), (40, 32, 20, true), (40.1, 32, 20, false),
        (0, 5, 19, false), // never in the first ten moves
    ])
    func acceptsADrawByTheRule(chance: Double, pieces: Int, halfMoves: Int, accepts: Bool) {
        #expect(DrawRule.accepts(chance: chance, pieces: pieces, halfMoves: halfMoves) == accepts)
    }

    /// White gives the queen away on move three and then shuffles.
    private let lost = "e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 a2a3 a7a6 a3a4 a6a5 h2h3 h7h6 h3h4 h6h5"

    @Test func looksAtFourOfItsTurnsInARow() throws {
        #expect(ResignRule.positions(in: try TestModel.game(lost)).count == 4)
        // One turn earlier it's behind only three times.
        #expect(ResignRule.positions(in: try TestModel.game("e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 a2a3 a7a6 a3a4 a6a5")).isEmpty)
        #expect(ResignRule.positions(in: try TestModel.game("e2e4 e7e5")).isEmpty)
    }
}

@Suite(.serialized, .enabled(if: StockfishTests.isThere)) struct EngineJudgementTests {
    @Test func aHintFindsTheMate() async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        #expect(try await engine.hintLine(in: Position(fen: "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1")).map(\.uci) == ["a1a8"])
        let over = try await engine.hintLine(in: Position(fen: "R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1"))
        #expect(over.isEmpty)
        await engine.close()
    }

    /// An ending that is dead level, one it's winning, and one it's losing.
    @Test(arguments: [
        ("8/5pk1/6p1/8/8/6P1/5PK1/8 b - - 0 40", true), ("8/5pk1/6p1/8/8/6P1/5PK1/r7 b - - 0 40", false),
        ("8/5pk1/6p1/8/8/6P1/5PK1/R7 b - - 0 40", true),
    ])
    func answersADrawOffer(fen: String, accepts: Bool) async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        let chance = try await engine.winningChance(in: Position(fen: fen), nodes: DrawRule.nodes)
        #expect(DrawRule.accepts(chance: chance, pieces: 7, halfMoves: 80) == accepts)
        await engine.close()
    }

    /// The offer comes on your turn, so the chance is the other side's.
    @Test func judgesFromItsOwnSide() async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        // Twenty quiet half-moves in which Black has lost the queen.
        let game = try TestModel.game("e2e4 e7e5 g1f3 d8h4 f3h4 a7a6 h4f3 b7b6 b1c3 g7g6 d2d3 f8g7 c1e3 h7h6 d1d2 g8e7 f1e2 d7d6 e1g1 c7c6")
        #expect(game.position.sideToMove == .white)
        #expect(try await engine.acceptsDraw(in: game, for: .black))
        #expect(try await !engine.acceptsDraw(in: game, for: .white))
        await engine.close()
    }

    @Test func resignsOnlyWhatIsLost() async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        // Black has only pawns.
        let bare = try Position(fen: "4k3/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQ - 0 1")
        #expect(try await engine.resigns(in: TestModel.game("g1f3 e7e6 b1c3 d7d6 e2e4 c7c6 d2d4", start: bare)))
        // A queen for a pawn is bad, but there is still something to hope for.
        #expect(try await !engine.resigns(in: TestModel.game("e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 a2a3 a7a6 a3a4 a6a5 h2h3 h7h6 h3h4 h6h5")))
        #expect(try await !engine.resigns(in: TestModel.game("e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c2c3 g8f6")))
        await engine.close()
    }

    @Test func searchesNoLongerThanItMay() async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        let asked = ContinuousClock.now
        let result = try await engine.search(.start, nodes: 2_000_000_000, within: .milliseconds(200))
        #expect(ContinuousClock.now - asked < .seconds(2))
        #expect(Position.start.legalMoves().contains(result.best))
        // A limit that is over must not stop the next search.
        #expect(try await engine.search(.start, nodes: 100_000, within: .seconds(20)).nodes >= 100_000)
        await engine.close()
    }

    @Test func asTheOpponentItUsesATwentiethOfItsTime() async throws {
        let engine = try Stockfish(network: StockfishTests.network)
        let asked = ContinuousClock.now
        let reply = try await engine.reply(in: .start, remaining: 4_000)
        #expect(ContinuousClock.now - asked < .seconds(1.5))
        #expect(Position.start.legalMoves().contains(reply))
        await engine.close()
    }

    @Test(.enabled(if: TestModel.isThere)) func trickyPlaysLegalMovesAndTheSameOneAgain() async throws {
        let engine = try Stockfish(network: StockfishTests.network, searches: 4)
        let opponent = ComputerOpponent(maia: try await TestModel.maia.value, stockfish: engine, setting: 1000, style: .tricky)
        let game = try TestModel.game("e2e4 e7e5 g1f3 b8c6 f1c4 g8f6")
        let first = try await opponent.reply(id: "a", log: "x", game: game).move
        #expect(game.position.legalMoves().contains(first))
        #expect(try await opponent.reply(id: "a", log: "x", game: game).move == first)
        let asked = ContinuousClock.now
        for number in 0..<20 { _ = try await opponent.reply(id: "\(number)", log: "x", game: game) }
        print("Tricky: \((ContinuousClock.now - asked) / 20) for each move")
        await engine.close()
    }
}
