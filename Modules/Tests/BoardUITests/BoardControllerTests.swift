import BoardUI
import ChessCore
import CoreGraphics
import Testing

@MainActor @Suite struct BoardControllerTests {
    static func controller(_ fen: String? = nil) throws -> BoardController {
        BoardController(game: Game(start: try fen.map { try Position(fen: $0) } ?? .start))
    }

    static func s(_ name: String) -> Square { Square(name)! }

    /// A finger down and up again on one square.
    static func tap(_ board: BoardController, _ name: String) {
        board.touchBegan(on: s(name), at: .zero)
        board.touchEnded(on: s(name))
    }

    /// A finger put down on `from`, moved far enough to be a drag, and lifted over `to`.
    static func drag(_ board: BoardController, _ from: String, _ to: String?) {
        board.touchBegan(on: s(from), at: .zero)
        board.touchMoved(to: CGPoint(x: 40, y: 40), over: to.map(s))
        board.touchEnded(on: to.map(s))
    }

    @Test func aHintGoesWithTheNextMove() throws {
        let board = try Self.controller()
        board.hint = .init(from: Self.s("e2"), to: Self.s("e4"))
        Self.tap(board, "d2") // choosing a piece leaves it
        #expect(board.hint != nil)
        Self.tap(board, "d4")
        #expect(board.hint == nil)
        board.hint = .init(from: Self.s("e7"))
        board.follow(Game())
        #expect(board.hint == nil)
    }

    @Test func notesGoWithTheNextPosition() throws {
        let board = try Self.controller()
        let notes = BoardController.Notes(arrows: [Move(uci: "e7e5")!], numbers: [Self.s("e5"): 1])
        board.notes = notes
        Self.tap(board, "d2")
        #expect(board.notes == notes)
        Self.tap(board, "d4")
        #expect(board.notes == nil)
        board.notes = notes
        board.follow(Game())
        #expect(board.notes == nil)
        board.notes = notes
        board.restart()
        #expect(board.notes == nil)
    }

    @Test func anAnnouncementIsMadeAgainEvenWithTheSameWords() throws {
        let board = try Self.controller()
        board.announce("Try the knight on g1")
        let first = board.announcement
        board.announce("Try the knight on g1")
        #expect(first?.text == board.announcement?.text && first != board.announcement)
    }

    @Test func pressingAPieceShowsWhereItCanGo() throws {
        let board = try Self.controller()
        Self.tap(board, "g1")
        #expect(board.selected == Self.s("g1"))
        #expect(Set(board.targets.keys) == [Self.s("f3"), Self.s("h3")])
        Self.tap(board, "g1")
        #expect(board.selected == nil && board.targets.isEmpty)
    }

    @Test func pressingAnotherPieceChangesTheChoice() throws {
        let board = try Self.controller()
        Self.tap(board, "g1")
        Self.tap(board, "b1")
        #expect(board.selected == Self.s("b1"))
    }

    @Test func pressAndPressMoves() throws {
        let board = try Self.controller()
        Self.tap(board, "e2")
        Self.tap(board, "e4")
        #expect(board.game.moves == [Move(uci: "e2e4")!])
        #expect(board.lastMove == Move(uci: "e2e4")!)
        #expect(board.selected == nil && board.drag == nil)
        Self.tap(board, "e7")
        Self.tap(board, "e5")
        #expect(board.game.moves.count == 2)
    }

    @Test func theOtherSideCannotBePickedUp() throws {
        let board = try Self.controller()
        Self.tap(board, "e7")
        #expect(board.selected == nil)
        Self.drag(board, "e7", "e5")
        #expect(board.game.moves.isEmpty)
    }

    @Test func anImpossibleSquareJustLetsGo() throws {
        let board = try Self.controller()
        Self.tap(board, "e2")
        Self.tap(board, "e5")
        #expect(board.selected == nil && board.game.moves.isEmpty)
    }

    @Test func draggingLiftsAtOnceAndMoves() throws {
        let board = try Self.controller()
        board.touchBegan(on: Self.s("g1"), at: .zero)
        #expect(board.selected == Self.s("g1"))
        #expect(board.drag == nil)
        board.touchMoved(to: CGPoint(x: 2, y: 2), over: Self.s("g1"))
        #expect(board.drag == nil, "a trembling finger is still a press")
        board.touchMoved(to: CGPoint(x: 30, y: -60), over: Self.s("f3"))
        #expect(board.drag == BoardController.Drag(from: Self.s("g1"), over: Self.s("f3")))
        #expect(board.dragLocation == CGPoint(x: 30, y: -60))
        board.touchEnded(on: Self.s("f3"))
        #expect(board.game.moves == [Move(uci: "g1f3")!] && board.drag == nil)
    }

    @Test(arguments: ["e5", "e2", "d2", nil] as [String?]) func aWrongOrMissingSquarePutsThePieceBack(target: String?) throws {
        let board = try Self.controller()
        Self.drag(board, "e2", target)
        #expect(board.game.moves.isEmpty && board.drag == nil)
        #expect(board.selected == Self.s("e2"))
    }

    @Test func aCancelledTouchPutsThePieceBack() throws {
        let board = try Self.controller()
        board.touchBegan(on: Self.s("e2"), at: .zero)
        board.touchMoved(to: CGPoint(x: 0, y: -90), over: Self.s("e4"))
        board.cancelTouch()
        board.touchEnded(on: Self.s("e4"))
        #expect(board.drag == nil && board.game.moves.isEmpty)
    }

    @Test func aSecondFingerIsIgnored() throws {
        let board = try Self.controller()
        board.touchBegan(on: Self.s("e2"), at: .zero)
        board.touchMoved(to: CGPoint(x: 0, y: -90), over: Self.s("e4"))
        board.touchBegan(on: Self.s("g1"), at: CGPoint(x: 100, y: 100))
        #expect(board.selected == Self.s("e2"))
        board.touchEnded(on: Self.s("e4"))
        #expect(board.game.moves == [Move(uci: "e2e4")!])
    }

    static let promoting = "4k3/P7/8/8/8/8/8/4K3 w - - 0 1"

    @Test func promotionWaitsForAChoice() throws {
        let board = try Self.controller(Self.promoting)
        Self.drag(board, "a7", "a8")
        #expect(board.promotion == BoardController.Promotion(from: Self.s("a7"), to: Self.s("a8")))
        #expect(board.game.moves.isEmpty)
        board.choose(.knight)
        #expect(board.game.moves == [Move(uci: "a7a8n")!] && board.promotion == nil)
    }

    @Test func promotionCanBeGivenUp() throws {
        let board = try Self.controller(Self.promoting)
        Self.drag(board, "a7", "a8")
        Self.tap(board, "e4")
        #expect(board.promotion == nil && board.game.moves.isEmpty)
    }

    @Test func turningTheBoardDropsWhatIsInTheAir() throws {
        let board = try Self.controller()
        board.touchBegan(on: Self.s("e2"), at: .zero)
        board.touchMoved(to: CGPoint(x: 0, y: -90), over: Self.s("e4"))
        board.turn()
        #expect(board.flipped && board.drag == nil)
        board.touchEnded(on: Self.s("e4"))
        #expect(board.game.moves.isEmpty)

        let other = try Self.controller(Self.promoting)
        Self.drag(other, "a7", "a8")
        other.turn()
        #expect(other.promotion == nil && other.game.moves.isEmpty)
    }

    @Test func startingAgain() throws {
        let board = try Self.controller()
        Self.tap(board, "e2")
        Self.tap(board, "e4")
        Self.tap(board, "e7")
        board.restart()
        #expect(board.game == Game() && board.lastMove == nil && board.selected == nil)
        #expect(board.pieces.count == 32)
    }

    @Test func nothingMovesAfterTheGameIsOver() throws {
        let board = try Self.controller()
        for (from, to) in [("f2", "f3"), ("e7", "e5"), ("g2", "g4"), ("d8", "h4")] {
            Self.tap(board, from)
            Self.tap(board, to)
        }
        #expect(board.game.outcome == Outcome(.black, .checkmate))
        #expect(board.beatenKing == Self.s("e1"))
        #expect(board.checkedKing == Self.s("e1"))
        Self.tap(board, "a2")
        #expect(board.selected == nil)
    }

    @Test func checkIsMarked() throws {
        let board = try Self.controller("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
        #expect(board.checkedKing == nil)
        Self.tap(board, "a1")
        Self.tap(board, "a8")
        #expect(board.checkedKing == Self.s("e8") && board.beatenKing == nil)
    }

    @Test func theCursorFollowsWhatYouSee() throws {
        let board = try Self.controller()
        board.moveCursor(.up)
        #expect(board.cursor == Self.s("e2"), "the first press shows the cursor where a game starts")
        board.moveCursor(.up)
        board.moveCursor(.left)
        #expect(board.cursor == Self.s("d3"))
        board.turn()
        board.moveCursor(.up)
        #expect(board.cursor == Self.s("d2"), "upward on a turned board is toward the first rank")
        for _ in 0..<9 { board.moveCursor(.right) }
        #expect(board.cursor == Self.s("a2"))
    }

    @Test func theKeyboardMovesPieces() throws {
        let board = try Self.controller()
        board.moveCursor(.up)
        board.activateCursor()
        board.moveCursor(.up)
        board.moveCursor(.up)
        board.activateCursor()
        #expect(board.game.moves == [Move(uci: "e2e4")!])
    }

    @Test func activatingASquareIsAPress() throws {
        let board = try Self.controller()
        board.activate(Self.s("e2"))
        board.activate(Self.s("e4"))
        #expect(board.game.moves == [Move(uci: "e2e4")!])
    }

    @Test func whatYouFeel() throws {
        let board = try Self.controller("4k3/8/8/3p4/4P3/8/8/R3K3 w - - 0 1")
        board.touchBegan(on: Self.s("e4"), at: .zero)
        #expect(board.feedback?.kind == .pickUp)
        board.touchMoved(to: CGPoint(x: 0, y: -50), over: Self.s("e5"))
        #expect(board.feedback?.kind == .hover)
        let serial = board.feedback?.serial
        board.touchMoved(to: CGPoint(x: 0, y: -51), over: Self.s("e5"))
        #expect(board.feedback?.serial == serial, "one tick for each square entered")
        board.touchEnded(on: Self.s("e5"))
        #expect(board.feedback?.kind == .setDown)
        Self.tap(board, "d5")
        Self.tap(board, "d4")
        Self.tap(board, "a1")
        Self.tap(board, "a8")
        #expect(board.feedback?.kind == .check)
        Self.tap(board, "e8")
        Self.tap(board, "d7")
        Self.tap(board, "e5")
        Self.tap(board, "e6")
        #expect(board.feedback?.kind == .check, "the pawn gives check")
        Self.tap(board, "d7")
        Self.tap(board, "e6")
        #expect(board.feedback?.kind == .capture)
    }
}
