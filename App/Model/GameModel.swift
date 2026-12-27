import BoardUI
import ChessCore
import Foundation
import GameSession
import Observation
import os
import Storage

/// One game on the screen: what the board shows, looking back, and what the buttons do.
@MainActor
@Observable
final class GameModel {
    enum Question: Identifiable {
        case resign, startAgain
        var id: Self { self }
    }
    /// First which piece to move, then where.
    enum Hint: Equatable { case none, asked, piece(Move), move(Move), failed }
    typealias HintSource = @Sendable (Position) async throws -> Move?

    let record: GameRecord
    let session: GameSession
    let board: BoardController
    let clock = GameClock()
    let you: Side
    /// How many half-moves the board shows while you look back, or nil for the game as it is.
    private(set) var viewed: Int?
    private(set) var hint = Hint.none
    private(set) var opening: String?
    /// Why the last change isn't saved.
    private(set) var savingProblem: DatabaseProblem?
    /// What happened to this game on the other device, until your next move.
    var notice: String?
    /// The game on the board, and its last move in words.
    private(set) var shown: Game
    private(set) var lastMove: String?
    /// The moves in the usual notation, for the list on the Mac.
    private(set) var moves: [String] = []
    /// What has been typed of a move (Mac).
    let typing = TypedText()
    var typed: String {
        get { typing.text }
        set { typing.text = newValue }
    }
    var question: Question?
    private(set) var lastTouch = ContinuousClock.now

    @ObservationIgnored private let saver: GameSaver
    /// Where the moves are saved: this game, or its second version if both devices played on.
    var savedID: String { saver.saved.withLock(\.id) }
    @ObservationIgnored private let names: OpeningNames?
    @ObservationIgnored private var noted: [Move] = []
    @ObservationIgnored private let hintSource: HintSource
    @ObservationIgnored private var hinting: Task<Void, Never>?

    init(record: GameRecord, state: GameState, board: BoardController, pace: Pace, opponent: any Opponent, database: GameDatabase,
         names: OpeningNames?, hint: @escaping HintSource = { _ in nil }) {
        hintSource = hint
        self.record = record
        self.board = board
        self.names = names
        you = record.you ?? .white
        shown = state.game
        saver = GameSaver(database: database, record: record)
        session = GameSession(id: record.id, state: state, human: you, pace: pace, aids: record.aids, opponent: opponent, store: saver)
        saver.report.withLock { $0 = { [weak self] in self?.savingProblem = $0 } }
        session.onChange = { [weak self] in self?.changed() }
        board.movers = [you]
        board.face(you)
        board.onPlay = { [weak self] in self?.played($0) }
        changed()
    }

    // MARK: The game

    var game: Game { session.state.game }
    var isOver: Bool { game.outcome != nil }
    var isYourTurn: Bool { session.isYourTurn }
    var lookingBack: Bool { viewed != nil }
    /// Half-moves on the board.
    var place: Int { viewed ?? game.moves.count }

    func enter() { session.enter() }

    /// Stops the clocks and returns once everything is saved.
    func leave() async {
        session.leave()
        clock.stop()
        await session.finishSaving()
    }

    func takeBack() {
        touched()
        // Never a move that isn't on the board just now: the first press only returns to the game.
        if lookingBack { returnToGame() } else { session.takeBack() }
    }

    func resign() {
        returnToGame()
        session.resign()
    }

    func askAgain() { session.askAgain() }

    func offerDraw() {
        returnToGame()
        session.offerDraw()
    }

    // MARK: Hints

    var canHint: Bool { isYourTurn && !lookingBack && hint != .asked }

    /// The first press shows which piece to move, the second one where.
    func showHint() {
        touched()
        guard canHint else { return }
        switch hint {
        case .piece(let move): show(.move(move))
        case .none, .failed:
            hint = .asked
            let position = game.position
            hinting = Task { [hintSource, weak self] in
                let move = try? await hintSource(position)
                guard !Task.isCancelled, let self else { return }
                guard let move, position.legalMoves().contains(move) else { return hint = .failed }
                session.noteHint()
                show(.piece(move))
            }
        case .asked, .move: break
        }
    }

    private func show(_ hint: Hint) {
        self.hint = hint
        switch hint {
        case .piece(let move): board.hint = .init(from: move.from)
        case .move(let move): board.hint = .init(from: move.from, to: move.to)
        default: board.hint = nil
        }
        if let words = GameWording.hint(hint, in: game.position) { board.announce(words) }
    }

    private func dropHint() {
        hinting?.cancel()
        hint = .none
        board.hint = nil
    }

    func touched() { lastTouch = .now }

    private func played(_ move: Move) {
        touched()
        notice = nil
        // The board already shows it. If the game refuses it, for example because time just ran out, it goes back.
        do { try session.play(move) } catch { board.follow(game) }
    }

    private func changed() {
        clock.follow(session)
        dropHint()
        if let viewed, viewed >= game.moves.count { self.viewed = nil }
        if noted != game.moves {
            note(game)
            opening = (try? names?.name(of: game))??.name
        }
        show()
    }

    /// Writes down the moves. Usually only the last one is new.
    private func note(_ game: Game) {
        var position = game.start, notes: [String] = []
        let kept = zip(noted, game.moves).prefix { $0 == $1 }.count
        for (index, move) in game.moves.enumerated() {
            notes.append(index < kept ? moves[index] : position.san(for: move))
            position = position.applying(move)
        }
        moves = notes
        noted = game.moves
    }

    // MARK: Looking back

    /// Shows the position after so many half-moves. The game itself goes on.
    func look(at place: Int) {
        touched()
        let place = min(max(place, 0), game.moves.count)
        guard place != self.place else { return }
        viewed = place == game.moves.count ? nil : place
        dropHint()
        show()
    }

    func step(_ count: Int) { look(at: place + count) }
    func returnToGame() { look(at: game.moves.count) }

    private func show() {
        if let viewed {
            var past = Game(start: game.start)
            for move in game.moves.prefix(viewed) { try? past.play(move) }
            shown = past
        } else {
            shown = game
        }
        board.movers = viewed == nil ? [you] : []
        board.follow(shown)
        var before = shown.start
        for move in shown.moves.dropLast() { before = before.applying(move) }
        lastMove = shown.moves.last.map { BoardWording.move($0, in: before) }
    }

    // MARK: Typing

    /// Plays what was typed. If it's no move, it stays so that you can correct it.
    func playTyped() {
        guard let move = Self.move(typed, in: game.position), viewed == nil, isYourTurn else { return }
        typed = ""
        board.play(move)
    }

    /// Plays what was typed on a board where the side to move may move, and says whether it could.
    static func play(typed: String, on board: BoardController) -> Bool {
        let position = board.game.position
        guard board.movers.contains(position.sideToMove), let move = move(typed, in: position) else { return false }
        board.play(move)
        return true
    }

    /// Reads `Nf3`, `nf3`, `exd5`, `e8=Q`, `0-0` or `g1f3`. Capitals only matter where two moves would be alike.
    static func move(_ text: String, in position: Position) -> Move? {
        func plain(_ text: String) -> String { text.filter { !"+#=x-!? ".contains($0) }.replacing("0", with: "O") }
        let text = plain(text), moves = position.legalMoves()
        guard !text.isEmpty else { return nil }
        if let move = moves.first(where: { plain(position.san(for: $0)) == text }) { return move }
        let alike = moves.filter { plain(position.san(for: $0)).lowercased() == text.lowercased() || $0.uci == text.lowercased() }
        return alike.count == 1 ? alike[0] : nil
    }
}

/// What has been typed of a move (Mac). It's an object, because a binding still gives the old text when two keys
/// come at once, and then a letter is lost.
@MainActor
@Observable
final class TypedText {
    var text = ""
}

/// Hands the game's states to the database, and tells the screen when one couldn't be saved.
private final class GameSaver: GameStore {
    let report = OSAllocatedUnfairLock<(@MainActor @Sendable (DatabaseProblem?) -> Void)?>(initialState: nil)
    let saved: OSAllocatedUnfairLock<GameRecord>
    private let database: GameDatabase

    init(database: GameDatabase, record: GameRecord) {
        self.database = database
        saved = OSAllocatedUnfairLock(initialState: record)
    }

    func save(_ snapshot: GameSnapshot) async throws {
        let tell = report.withLock { $0 }
        let record = saved.withLock { $0 }, now = snapshot.now.map { [$0.white, $0.black] }
        do {
            do {
                try TestHooks.checkSpace()
                try await database.savePlay(of: record, log: snapshot.log, left: snapshot.left, now: now, aids: snapshot.aids)
            } catch DatabaseProblem.outdated {
                // The other device's moves came first. Ours are kept beside them, and the game goes on there.
                let id = try await database.keepPlaying(record, log: snapshot.log, left: snapshot.left, now: now)
                if id != record.id, let second = try await database.game(id) { saved.withLock { $0 = second } }
            }
            await tell?(nil)
        } catch {
            await tell?(error as? DatabaseProblem ?? .other("\(error)"))
            throw error
        }
    }
}
