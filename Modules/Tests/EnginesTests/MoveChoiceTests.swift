import ChessCore
@testable import Engines
import Testing

@Suite struct MoveChoiceTests {
    func chances(_ values: [(String, Double)]) -> [MoveChance] { values.map { MoveChance(move: Move(uci: $0.0)!, chance: $0.1) } }

    /// Worked out separately with Python's hashlib.
    @Test func theRandomNumberFollowsFromTheGame() {
        let id = "50d858e0985ecc7f60418aaf0cc5ab58"
        #expect(abs(MoveChoice.number(id: id, log: "e2e4") - 0.8966377191187114) < 1e-15)
        #expect(abs(MoveChoice.number(id: id, log: "e2e4 e7e5 <2 d2d4") - 0.8988520417498587) < 1e-15)
    }

    @Test func drawsInAlphabeticalOrderByShare() {
        let given = chances([("g1f3", 0.5), ("d2d4", 0.2), ("e2e4", 0.3)])
        #expect(MoveChoice.draw(given, number: 0)?.uci == "d2d4")
        #expect(MoveChoice.draw(given, number: 0.199)?.uci == "d2d4")
        #expect(MoveChoice.draw(given, number: 0.201)?.uci == "e2e4")
        #expect(MoveChoice.draw(given, number: 0.501)?.uci == "g1f3")
        #expect(MoveChoice.draw(given, number: 0.9999999999999999)?.uci == "g1f3")
        #expect(MoveChoice.draw(chances([("a2a3", 1), ("h2h3", 0)]), number: 0.9999999999999999)?.uci == "a2a3")
        #expect(MoveChoice.draw([], number: 0.5) == nil)
    }

    @Test func followsTheOpeningForAsLongAsYouDo() throws {
        let line = "e2e4 e7e5 g1f3".split(separator: " ").map { Move(uci: $0)! }
        #expect(MoveChoice.book(try TestModel.game(""), opening: line)?.uci == "e2e4")
        #expect(MoveChoice.book(try TestModel.game("e2e4 e7e5"), opening: line)?.uci == "g1f3")
        #expect(MoveChoice.book(try TestModel.game("e2e4 c7c5"), opening: line) == nil)
        #expect(MoveChoice.book(try TestModel.game("e2e4 e7e5 g1f3"), opening: line) == nil)
        #expect(MoveChoice.book(try TestModel.game("", start: Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")), opening: line) == nil)
    }

    /// Kf7 or Qf7 leaves the king in the corner without a move.
    @Test func stalematesAQuarterAsOftenWhenFarAhead() throws {
        let game = Game(start: try Position(fen: "7k/8/6K1/8/8/8/8/5Q2 w - - 0 1"))
        let result = MoveChoice.farAhead(chances([("f1f7", 0.4), ("f1f8", 0.6)]), in: game)
        #expect(abs(result[0].chance - 0.1 / 0.7) < 1e-12)
        #expect(abs(result[1].chance - 0.6 / 0.7) < 1e-12)
    }

    @Test func neverRepeatsForTheThirdTimeWhenFarAhead() throws {
        let start = try Position(fen: "7k/8/8/8/8/8/8/K3Q3 w - - 0 1")
        let game = try TestModel.game("e1e2 h8g8 e2e1 g8h8 e1e2 h8g8 e2e1 g8h7 e1e3 h7g8", start: start)
        // e3e1 would give the position with the queen on e1 and the king on g8 for the third time.
        let result = MoveChoice.farAhead(chances([("e3e1", 0.9), ("e3e2", 0.1)]), in: game)
        #expect(result.map(\.chance) == [0, 1])
    }

    @Test func leavesEverythingAloneWithFourPointsOrWhenNothingElseIsLeft() throws {
        let four = Game(start: try Position(fen: "7k/8/6K1/8/8/8/P7/4B3 w - - 0 1"))
        let given = chances([("e1f2", 0.5), ("a2a3", 0.5)])
        #expect(MoveChoice.farAhead(given, in: four) == given)
        let start = try Position(fen: "7k/8/8/8/8/8/8/K3Q3 w - - 0 1")
        let game = try TestModel.game("e1e2 h8g8 e2e1 g8h8 e1e2 h8g8 e2e1 g8h7 e1e3 h7g8", start: start)
        let only = chances([("e3e1", 1)])
        #expect(MoveChoice.farAhead(only, in: game) == only)
    }

    @Test func theOtherSidesLeadDoesNotCount() throws {
        let game = Game(start: try Position(fen: "7k/8/6K1/8/8/8/8/5Q2 b - - 0 1"))
        let given = chances([("h8g8", 1)])
        #expect(MoveChoice.farAhead(given, in: game) == given)
    }
}
