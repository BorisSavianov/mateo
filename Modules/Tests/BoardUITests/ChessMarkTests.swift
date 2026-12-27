import ChessCore
import Testing
@testable import BoardUI

/// What is stamped in a player's band: check, mate and how a game ended, in chess's own marks.
@Suite struct ChessMarkTests {
    static func game(_ moves: [(String, String)]) throws -> Game {
        var game = Game()
        for (from, to) in moves { try game.play(Move(from: Square(from)!, to: Square(to)!)) }
        return game
    }

    @Test func nothingIsStampedWhileAGameGoesQuietly() throws {
        let game = try Self.game([("e2", "e4")])
        #expect(ChessMark.band(.white, you: .white, in: game) == nil && ChessMark.band(.black, you: .white, in: game) == nil)
    }

    @Test func checkIsStampedOnTheSideThatIsChecked() throws {
        let game = try Self.game([("e2", "e4"), ("f7", "f5"), ("d1", "h5")])
        #expect(ChessMark.band(.black, you: .white, in: game) == "+")
        #expect(ChessMark.band(.white, you: .white, in: game) == nil)
    }

    @Test func mateIsStampedOnYourBandWhoeverWon() throws {
        let game = try Self.game([("f2", "f3"), ("e7", "e5"), ("g2", "g4"), ("d8", "h4")])
        #expect(ChessMark.band(.white, you: .white, in: game) == "#")
        #expect(ChessMark.band(.black, you: .white, in: game) == nil)
    }

    @Test func otherEndingsAreStampedWithTheResult() throws {
        var resigned = try Self.game([("e2", "e4")])
        resigned.resign(.white)
        #expect(ChessMark.band(.white, you: .white, in: resigned) == "0–1")
        var drawn = try Self.game([("e2", "e4")])
        drawn.agreeDraw()
        #expect(ChessMark.band(.white, you: .white, in: drawn) == "½–½")
        var won = try Self.game([("e2", "e4")])
        won.resign(.black)
        #expect(ChessMark.band(.white, you: .white, in: won) == "1–0")
    }
}
