import ChessCore
import Testing
@testable import MateoTest

@MainActor @Suite struct TestHooksTests {
    @Test func startsFromMoves() {
        let game = TestHooks.game(position: nil, moves: "e2e4 d7d5 e4d5")
        #expect(game.moves.count == 3)
        #expect(game.captured(by: .white) == [.pawn])
    }

    @Test func movesFollowTheGivenPosition() {
        let game = TestHooks.game(position: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", moves: "e2e4")
        #expect(game.position.fen == "4k3/8/8/8/4P3/8/8/4K3 b - - 0 1")
    }

    @Test func stopsAtTheFirstMoveThatIsNotAllowed() {
        let game = TestHooks.game(position: nil, moves: "e2e4 e2e4 d7d5")
        #expect(game.moves.count == 1)
    }

    @Test func nothingGivenIsANormalGame() {
        #expect(TestHooks.game(position: nil, moves: nil).position == Game().position)
    }
}
