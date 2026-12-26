import BoardUI
import ChessCore
import CoreGraphics
import Testing

/// The board shows a game that something else runs.
@MainActor @Suite struct FollowingTests {
    static func game(_ moves: String, from fen: String? = nil) throws -> Game {
        var game = Game(start: try fen.map { try Position(fen: $0) } ?? .start)
        for move in moves.split(separator: " ") { try game.play(Move(uci: move)!) }
        return game
    }

    static func id(_ board: BoardController, _ square: String) -> Int? {
        board.pieces.first { $0.square == Square(square)! }?.id
    }

    @Test func onlyTheGivenSideCanBePickedUp() throws {
        let board = BoardController(game: try Self.game("e2e4"))
        board.movers = [.white]
        BoardControllerTests.tap(board, "e7")
        #expect(board.selected == nil)
        board.movers = [.black]
        BoardControllerTests.tap(board, "e7")
        #expect(board.selected == Square("e7"))
    }

    @Test func aMoveIsPassedOn() throws {
        let board = BoardController()
        var played: [Move] = []
        board.onPlay = { played.append($0) }
        BoardControllerTests.tap(board, "e2")
        BoardControllerTests.tap(board, "e4")
        #expect(played == [Move(uci: "e2e4")!])
        board.follow(try Self.game("e2e4 e7e5")) // not one of ours
        #expect(played.count == 1)
    }

    @Test func theNextMoveSlides() throws {
        let board = BoardController(game: try Self.game("e2e4")), pawn = Self.id(board, "e7")
        board.follow(try Self.game("e2e4 e7e5"))
        #expect(Self.id(board, "e5") == pawn)
        #expect(board.lastMove == Move(uci: "e7e5"))
        #expect(board.announcement?.text == "Pawn to e5")
        #expect(board.feedback?.kind == .setDown)
    }

    @Test func aTakebackSlidesBackAndSaysNothing() throws {
        let board = BoardController(game: try Self.game("e2e4 d7d5 e4d5 d8d5"))
        let pawn = Self.id(board, "d5"), knight = Self.id(board, "g1")
        board.follow(try Self.game("e2e4 d7d5"))
        #expect(board.pieces.count == 32)
        #expect(Self.id(board, "g1") == knight)
        #expect(Self.id(board, "d8") == pawn) // the queen that stood on d5
        #expect(board.lastMove == Move(uci: "d7d5"))
        #expect(board.announcement == nil && board.feedback == nil)
    }

    @Test func aChosenPieceIsLetGoWhenThePositionChanges() throws {
        let board = BoardController(game: try Self.game("e2e4 e7e5"))
        BoardControllerTests.tap(board, "g1")
        board.follow(try Self.game("e2e4 e7e5"))
        #expect(board.selected == Square("g1")) // nothing changed
        board.follow(try Self.game(""))
        #expect(board.selected == nil && board.targets.isEmpty)
    }

    @Test func anEndWithoutAMoveIsShown() throws {
        let board = BoardController(game: try Self.game("e2e4 e7e5"))
        BoardControllerTests.tap(board, "g1")
        var over = try Self.game("e2e4 e7e5")
        over.resign(.white)
        board.follow(over)
        #expect(board.beatenKing == Square("e1"))
        #expect(board.selected == nil)
        #expect(board.feedback?.kind == .gameOver)
    }

    @Test func everyStepOfAGameKeepsThePiecesRight() throws {
        let moves = "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 e1g1 f6e4 f1e1 d7d5 c4d5 d8d5 b1c3 d5a5 c3e4 c8e6 e4g5 e8c8"
        let all = moves.split(separator: " ").map(String.init), board = BoardController()
        var random = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let game = try Self.game(all.prefix(Int.random(in: 0...all.count, using: &random)).joined(separator: " "))
            board.follow(game)
            #expect(board.pieces.count == Square.all.count { game.position.piece(on: $0) != nil })
            #expect(board.pieces.allSatisfy { game.position.piece(on: $0.square) == $0.piece })
            #expect(Set(board.pieces.map(\.id)).count == board.pieces.count)
        }
    }
}
