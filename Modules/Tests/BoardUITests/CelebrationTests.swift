import BoardUI
import ChessCore
import Testing

@MainActor @Suite struct CelebrationTests {
    private let square = Square("e4")!

    @Test func eachOneDiffersAndOnlyABrilliantJolts() throws {
        let board = BoardController()
        #expect(board.celebration == nil && board.jolts == 0)
        board.celebrate(.brilliant, on: square)
        let first = try #require(board.celebration)
        #expect(first.kind == .brilliant && first.square == square && board.jolts == 1)
        board.celebrate(.strong, on: square)
        #expect(board.celebration?.serial != first.serial && board.jolts == 1)
    }

    @Test func whateverComesNextClearsIt() throws {
        let board = BoardController()
        board.celebrate(.strong, on: square)
        board.follow(Game()) // the same position: nothing has happened
        #expect(board.celebration != nil)
        board.follow(try FollowingTests.game("e2e4"))
        #expect(board.celebration == nil)
        board.celebrate(.strong, on: square)
        board.play(Move(uci: "e7e5")!)
        #expect(board.celebration == nil)
        board.celebrate(.brilliant, on: square)
        board.restart()
        #expect(board.celebration == nil)
    }
}
