import ChessCore
import CoreGraphics
import Foundation
import Observation

/// Everything that happens on the board: what is picked up, where it may go, and the game it moves.
/// It knows squares and touches, and nothing about drawing.
@MainActor
@Observable
public final class BoardController {
    public struct Drag: Equatable, Sendable {
        public let from: Square
        public var over: Square?

        public init(from: Square, over: Square?) {
            self.from = from
            self.over = over
        }
    }

    public struct Promotion: Equatable, Sendable {
        public let from: Square
        public let to: Square

        public init(from: Square, to: Square) {
            self.from = from
            self.to = to
        }
    }

    /// What a review points out: moves as arrows, and the squares its sentences talk about.
    public struct Notes: Equatable, Sendable {
        public var arrows: [Move]
        /// The number each square carries, the same as beside its sentence.
        public var numbers: [Square: Int]

        public init(arrows: [Move] = [], numbers: [Square: Int] = [:]) {
            self.arrows = arrows
            self.numbers = numbers
        }
    }

    /// The piece to move, and where to once you ask again.
    public struct Hint: Equatable, Sendable {
        public let from: Square
        public let to: Square?

        public init(from: Square, to: Square? = nil) {
            self.from = from
            self.to = to
        }
    }

    /// Something worth feeling. `serial` makes two of a kind in a row differ.
    public struct Feedback: Equatable, Sendable {
        public enum Kind: Equatable, Sendable { case pickUp, hover, setDown, capture, check, gameOver }
        public let kind: Kind
        public let serial: Int
    }

    /// A move worth stopping for. `serial` makes two in a row differ.
    public struct Celebration: Equatable, Sendable {
        public enum Kind: Equatable, Sendable { case brilliant, strong }
        public let square: Square
        public let kind: Kind
        public let serial: Int
    }

    public struct Announcement: Equatable, Sendable {
        public let text: String
        public let serial: Int
    }

    public enum Direction: Sendable { case up, down, left, right }

    private struct Touch {
        let square: Square?
        let point: CGPoint
        let wasSelected: Bool
    }

    /// A finger may tremble this far, in points, and still be pressing.
    static let dragThreshold: CGFloat = 6

    public private(set) var game: Game
    public private(set) var selected: Square?
    /// Where the selected piece may go. A promotion has several moves to one square.
    public private(set) var targets: [Square: [Move]] = [:]
    public private(set) var drag: Drag?
    /// Where the finger is during a drag. Only the floating piece reads it.
    public private(set) var dragLocation: CGPoint = .zero
    public private(set) var promotion: Promotion?
    public private(set) var lastMove: Move?
    /// How long the last move takes to slide, in seconds.
    public private(set) var slideDuration = Motion.slide(squares: 4)
    public private(set) var flipped = false
    /// The keyboard's place on the board, shown once an arrow key is used.
    public private(set) var cursor: Square?
    public private(set) var feedback: Feedback?
    public private(set) var announcement: Announcement?
    /// Shown until the position changes.
    public private(set) var celebration: Celebration?
    /// How many times the board has had a brilliant move to jump at.
    public private(set) var jolts = 0
    /// The sides whose pieces can be moved here: both on a board for two, yours in a game.
    public var movers: Set<Side> = [.white, .black]
    /// Shown until the position changes.
    public var hint: Hint?
    /// Shown until the position changes.
    public var notes: Notes?
    /// Told about every move made on this board, once it's shown.
    @ObservationIgnored public var onPlay: ((Move) -> Void)?

    private var tokens: PieceTokens
    @ObservationIgnored private var touch: Touch?
    @ObservationIgnored private var serial = 0

    public init(game: Game = Game()) {
        self.game = game
        tokens = PieceTokens(game.position)
    }

    public var pieces: [PieceTokens.Token] { tokens.all }

    public var checkedKing: Square? {
        game.position.isCheck ? game.position.kingSquare(of: game.position.sideToMove) : nil
    }

    /// The king to lay on its side: after checkmate or resignation.
    public var beatenKing: Square? {
        guard let outcome = game.outcome, outcome.reason == .checkmate || outcome.reason == .resignation else { return nil }
        return game.position.kingSquare(of: outcome.result == .white ? .black : .white)
    }

    // MARK: Touches

    public func touchBegan(on square: Square?, at point: CGPoint) {
        guard touch == nil else { return } // a second finger
        touch = Touch(square: square, point: point, wasSelected: square != nil && square == selected)
        cursor = nil
        guard promotion == nil, let square, canPickUp(square) else { return }
        select(square)
        send(.pickUp)
    }

    public func touchMoved(to point: CGPoint, over square: Square?) {
        guard let touch else { return }
        if drag == nil {
            guard let from = touch.square, from == selected, canPickUp(from),
                  hypot(point.x - touch.point.x, point.y - touch.point.y) > Self.dragThreshold else { return }
            dragLocation = point
            drag = Drag(from: from, over: from)
        }
        dragLocation = point
        guard drag?.over != square else { return }
        drag?.over = square
        if let square, targets[square] != nil { send(.hover) }
    }

    public func touchEnded(on square: Square?) {
        guard let touch else { return }
        self.touch = nil
        if promotion != nil {
            promotion = nil // a press beside the strip gives the move up
            return
        }
        if let drag {
            self.drag = nil
            if let square, square != drag.from { move(from: drag.from, to: square, dragged: true) }
            return
        }
        guard let square, square == touch.square else { return }
        if canPickUp(square) {
            if touch.wasSelected { deselect() }
            return
        }
        if let selected, move(from: selected, to: square, dragged: false) { return }
        deselect()
    }

    /// The touch was taken away: whatever was in the air goes back.
    public func cancelTouch() {
        touch = nil
        drag = nil
    }

    // MARK: Buttons, keyboard and VoiceOver

    /// The same as a press on a square.
    public func activate(_ square: Square) {
        guard touch == nil else { return }
        touchBegan(on: square, at: .zero)
        touchEnded(on: square)
    }

    public func choose(_ kind: PieceKind) {
        guard let promotion else { return }
        self.promotion = nil
        play(Move(from: promotion.from, to: promotion.to, promotion: kind), dragged: false)
    }

    public func moveCursor(_ direction: Direction) {
        let geometry = BoardGeometry(side: 8, flipped: flipped)
        guard let cursor else {
            self.cursor = geometry.square(column: flipped ? 3 : 4, row: 6)
            return
        }
        var (column, row) = geometry.place(of: cursor)
        switch direction {
        case .up: row -= 1
        case .down: row += 1
        case .left: column -= 1
        case .right: column += 1
        }
        self.cursor = geometry.square(column: min(max(column, 0), 7), row: min(max(row, 0), 7))
    }

    public func activateCursor() {
        guard let cursor else { return }
        activate(cursor)
        self.cursor = cursor
    }

    public func escape() {
        cancelTouch()
        promotion = nil
        deselect()
        cursor = nil
    }

    public func turn() {
        cancelTouch()
        promotion = nil
        flipped.toggle()
    }

    /// Turns the board so that `side` is at the bottom.
    public func face(_ side: Side) {
        if flipped != (side == .black) { turn() }
    }

    public func restart(_ game: Game = Game()) {
        cancelTouch()
        promotion = nil
        deselect()
        self.game = game
        tokens.reset(game.position)
        lastMove = nil
        cursor = nil
        hint = nil
        notes = nil
        celebration = nil
        feedback = nil
        announcement = nil
    }

    public func celebrate(_ kind: Celebration.Kind, on square: Square) {
        serial += 1
        celebration = Celebration(square: square, kind: kind, serial: serial)
        if kind == .brilliant { jolts += 1 }
    }

    /// Says something about the board to those who can't see it.
    public func announce(_ text: String) {
        serial += 1
        announcement = Announcement(text: text, serial: serial)
    }

    // MARK: Following

    /// Shows the game as something else has it: the next move, a takeback, an end or any earlier position.
    public func follow(_ other: Game) {
        guard other.start != game.start || other.moves != game.moves || other.outcome != game.outcome else { return }
        cancelTouch()
        promotion = nil
        hint = nil
        notes = nil
        celebration = nil
        deselect()
        if other.start == game.start, other.moves.count == game.moves.count + 1, other.moves.starts(with: game.moves) {
            show(other.moves.last!, in: other, dragged: false)
        } else if other.start == game.start, other.moves == game.moves {
            game = other
            if other.outcome != nil { send(.gameOver) }
        } else {
            game = other
            slideDuration = Motion.slide(squares: 7)
            tokens.match(other.position)
            lastMove = other.moves.last
            announcement = nil
            feedback = nil
        }
    }

    // MARK: Moving

    private func canPickUp(_ square: Square) -> Bool {
        guard game.outcome == nil, movers.contains(game.position.sideToMove) else { return false }
        return game.position.piece(on: square)?.side == game.position.sideToMove
    }

    private func select(_ square: Square) {
        selected = square
        targets = Dictionary(grouping: game.position.legalMoves().filter { $0.from == square }, by: \.to)
    }

    private func deselect() {
        selected = nil
        targets = [:]
    }

    /// Plays or asks about the move between two squares, if there is one.
    @discardableResult
    private func move(from: Square, to: Square, dragged: Bool) -> Bool {
        guard from == selected, let moves = targets[to] else { return false }
        if moves.count > 1 {
            promotion = Promotion(from: from, to: to)
            deselect()
        } else {
            play(moves[0], dragged: dragged)
        }
        return true
    }

    private func play(_ move: Move, dragged: Bool) {
        var after = game
        guard (try? after.play(move)) != nil else { return }
        show(move, in: after, dragged: dragged)
        onPlay?(move)
    }

    /// Plays a move from anywhere but the squares, such as a typed one.
    public func play(_ move: Move) {
        guard movers.contains(game.position.sideToMove) else { return }
        promotion = nil
        play(move, dragged: false)
    }

    /// `after` is the game with the move in it.
    private func show(_ move: Move, in after: Game, dragged: Bool) {
        let before = game.position
        let captures = before.capturedSquare(by: move) != nil
        game = after
        hint = nil
        notes = nil
        celebration = nil
        // A dragged piece is already there and only has to land.
        let distance = hypot(Double(move.to.file - move.from.file), Double(move.to.rank - move.from.rank))
        slideDuration = dragged ? Motion.drop : Motion.slide(squares: distance)
        tokens.apply(move, in: before)
        lastMove = move
        deselect()
        send(game.outcome != nil ? .gameOver : game.position.isCheck ? .check : captures ? .capture : .setDown)
        serial += 1
        announcement = Announcement(text: BoardWording.move(move, in: before), serial: serial)
    }

    private func send(_ kind: Feedback.Kind) {
        serial += 1
        feedback = Feedback(kind: kind, serial: serial)
    }
}
