import ChessCore
import Lessons
import Testing

private func game(_ fen: String, _ moves: String = "") -> Game {
    var game = Game(start: try! Position(fen: fen))
    for move in moves.split(separator: " ") { try! game.play(Move(uci: String(move))!) }
    return game
}

private let pawnOnTheSeventh = "8/4P1k1/8/8/8/8/8/4K3 w - - 0 1"
private let kings = "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"
private let stalemate = "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"
private let mated = "R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1"

@Suite struct PlayOutTests {
    private func verdict(_ goal: LessonPosition.Goal, _ game: Game, side: Side = .white, chance: Double) -> PlayOut.Verdict {
        var playOut = PlayOut(goal: goal, side: side)
        return playOut.judge(game, chance: chance)
    }

    @Test func queeningIsThrownBelowEighty() {
        #expect(verdict(.queen, game(pawnOnTheSeventh), chance: 79) == .thrown)
        #expect(verdict(.queen, game(pawnOnTheSeventh), chance: 80) == .goOn)
    }

    @Test func theNewQueenCountsOnceTheReplyIsMade() {
        #expect(verdict(.queen, game(pawnOnTheSeventh, "e7e8q"), chance: 100) == .goOn)
        #expect(verdict(.queen, game(pawnOnTheSeventh, "e7e8q g7f6"), chance: 100) == .reached)
        #expect(verdict(.queen, game(pawnOnTheSeventh, "e7e8q g7f6"), chance: 79) == .thrown)
    }

    @Test func holdingIsReachedAfterThatManyMovesAndTheirReplies() {
        var playOut = PlayOut(goal: .hold(moves: 2), side: .white)
        #expect(playOut.judge(game(kings, "e1d2"), chance: 50) == .goOn)
        #expect(playOut.judge(game(kings, "e1d2 e8d7"), chance: 50) == .goOn)
        #expect(playOut.judge(game(kings, "e1d2 e8d7 d2c3"), chance: 50) == .goOn)
        #expect(playOut.judge(game(kings, "e1d2 e8d7 d2c3 d7c6"), chance: 50) == .reached)
    }

    @Test func holdingCountsBlacksOwnMoves() {
        #expect(verdict(.hold(moves: 1), game(kings, "e1d2"), side: .black, chance: 50) == .goOn)
        #expect(verdict(.hold(moves: 1), game(kings, "e1d2 e8d7 d2c3"), side: .black, chance: 50) == .reached)
    }

    @Test func holdingIsThrownBelowThirty() {
        #expect(verdict(.hold(moves: 9), game(kings), chance: 29) == .thrown)
        #expect(verdict(.hold(moves: 9), game(kings), chance: 30) == .goOn)
    }

    @Test func aStalemateHoldsAndDoesNotQueen() {
        #expect(verdict(.hold(moves: 9), game(stalemate), chance: 50) == .reached)
        #expect(verdict(.queen, game(stalemate), chance: 100) == .thrown)
    }

    @Test func mateEndsItEitherWay() {
        #expect(verdict(.queen, game(mated), chance: 0) == .reached)
        #expect(verdict(.hold(moves: 9), game(mated), side: .black, chance: 100) == .thrown)
    }
}
