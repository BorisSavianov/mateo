import ChessCore
@testable import Engines
import Foundation
import Testing

@Suite struct StyleTests {
    struct Judged: Decodable { let position: String; let moves: [String: [Double]] }

    /// 120 positions judged by the program that measured the styles in Phase 5 (Scripts/styles/fixtures.py).
    @Test func thePointsAreThoseThatWereMeasured() throws {
        let all = try JSONDecoder().decode([Judged].self, from: TestModel.fixture("styles", "json"))
        #expect(all.count == 120)
        for judged in all {
            let position = try Position(fen: judged.position)
            try #require(Set(position.legalMoves().map(\.uci)) == Set(judged.moves.keys))
            for move in position.legalMoves() {
                let wanted = judged.moves[move.uci]!
                #expect(abs(StyleRules.points(move, in: position, .aggressive) - wanted[0]) < 1e-5, "\(judged.position) \(move.uci)")
                #expect(abs(StyleRules.points(move, in: position, .solid) - wanted[1]) < 1e-5, "\(judged.position) \(move.uci)")
            }
        }
    }

    private func chances(_ values: [(String, Double)]) -> [MoveChance] { values.map { MoveChance(move: Move(uci: $0.0)!, chance: $0.1) } }

    @Test func aStyleChangesOnlyMovesAPlayerWouldThinkOf() {
        let given = chances([("e2e4", 0.6), ("d2d4", 0.31), ("g1f3", 0.06), ("a2a3", 0.029), ("h2h3", 0.001)])
        #expect(StyleRules.plausible(given) == [0, 1, 2])
        // 4% is over the 3%, but less than a tenth of the likeliest.
        #expect(StyleRules.plausible(chances([("e2e4", 0.95), ("d2d4", 0.04)])) == [0])
        #expect(StyleRules.plausible([]) == [])
    }

    @Test func theNaturalStyleChangesNothing() throws {
        let given = chances([("e2e4", 0.6), ("d2d4", 0.4)])
        #expect(StyleRules.shifted(given, in: .start, .natural) == given)
    }

    /// Bxf7+ is a check: e to the power of its points.
    @Test func aggressiveMakesACheckLikelier() throws {
        let game = try TestModel.game("e2e4 e7e5 f1c4 b8c6")
        let given = chances([("c4f7", 0.1), ("g1f3", 0.88), ("a2a3", 0.02)])
        let result = StyleRules.shifted(given, in: game.position, .aggressive)
        let points = StyleRules.points(Move(uci: "c4f7")!, in: game.position, .aggressive)
        #expect(points >= 1)
        #expect(abs(result[0].chance - 0.1 * exp(points)) < 1e-12)
        #expect(result[2] == given[2])
    }

    /// For moves within 6 points of the best: a fifteenth of the gain, from 0 to 1.
    @Test func trickyLikesMovesWhoseNaturalReplyIsAMistake() {
        let given = chances([("e2e4", 0.4), ("d2d4", 0.3), ("g1f3", 0.2), ("b1c3", 0.1)])
        let result = StyleRules.tricky(given, gains: [0: (now: 55, then: 55), 1: (now: 50, then: 57.5), 2: (now: 49.1, then: 90), 3: (now: 48.9, then: 100)])
        #expect(result[0].chance == 0.4)
        #expect(abs(result[1].chance - 0.3 * exp(0.5)) < 1e-12)
        #expect(abs(result[2].chance - 0.2 * exp(1)) < 1e-12)
        #expect(result[3].chance == 0.1) // too weak a move to set a trap with
        #expect(StyleRules.tricky(given, gains: [0: (now: 55, then: 40)])[0].chance == 0.4)
        #expect(StyleRules.tricky(given, gains: [:]) == given)
    }

    /// Tricky plays about 50 points stronger, so the same rating is a lower setting.
    @Test func trickyIsSetFiftyPointsLower() {
        #expect(ComputerOpponent.setting(forLabel: 1000, style: .tricky) == ComputerOpponent.setting(forLabel: 950))
        #expect(ComputerOpponent.setting(forLabel: 1000, style: .solid) == 1067)
        #expect(ComputerOpponent.setting(forLabel: 600, style: .tricky) == 600)
    }
}
