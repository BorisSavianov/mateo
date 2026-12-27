import BoardUI
import ChessCore
import Foundation
import Observation
import Review

/// Find a better move: the position before a key moment, your tries, and the line that would have been better.
@MainActor
@Observable
final class BetterMove {
    /// What is known about the moment before you try.
    struct Moment: Equatable {
        let before: Position
        let played: Move
        /// The engine's best line from there, and its score.
        let line: [Move]
        let best: Score
    }

    enum State: Equatable {
        case off
        case trying, checking
        /// This try wasn't good enough. The piece goes back.
        case wrong(Move)
        /// It loses less than five points against the best.
        case right(Move)
        /// The line is being played, or has been.
        case showing
        case failed
    }

    /// A try may lose this much of the winning chance and still count (data reference, section 13).
    static let allowance = 5.0

    typealias Check = @Sendable (Position) async throws -> Score

    private(set) var state = State.off
    private(set) var moment: Moment?
    let board: BoardController
    @ObservationIgnored private let check: Check
    @ObservationIgnored private let pace: Duration
    @ObservationIgnored private var work: Task<Void, Never>?

    /// `check` gives a position's score. `pace` is how long each move of a line stays before the next.
    init(board: BoardController, pace: Duration = .milliseconds(1100), check: @escaping Check) {
        self.board = board
        self.pace = pace
        self.check = check
    }

    var isOn: Bool { state != .off }
    /// You've found it, or asked for it, so the words may name the better move.
    var isAnswered: Bool {
        switch state {
        case .right, .showing: true
        default: false
        }
    }

    /// Puts the position back and waits for your move.
    func begin(_ moment: Moment) {
        work?.cancel()
        self.moment = moment
        state = .trying
        board.follow(Game(start: moment.before))
        board.movers = [moment.before.sideToMove]
    }

    func stop() {
        work?.cancel()
        work = nil
        moment = nil
        state = .off
        board.movers = []
    }

    /// A move you made on the board.
    func tried(_ move: Move) {
        guard let moment, state != .off, !isAnswered, state != .checking else { return }
        board.movers = []
        if move == moment.line.first { return settle(.right(move)) }
        if move == moment.played { return putBack(.wrong(move)) }
        let after = moment.before.applying(move)
        if after.legalMoves().isEmpty { return judge(move, chance: after.isCheck ? 100 : 50) }
        state = .checking
        work = Task { [check] in
            let score = try? await check(after)
            guard !Task.isCancelled else { return }
            if let score { judge(move, chance: score.winningChance(for: moment.before.sideToMove)) } else { putBack(.failed) }
        }
    }

    private func judge(_ move: Move, chance: Double) {
        guard let moment else { return }
        let loss = moment.best.winningChance(for: moment.before.sideToMove) - chance
        if loss < Self.allowance { settle(.right(move)) } else { putBack(.wrong(move)) }
    }

    private func settle(_ new: State) {
        state = new
        if let words { board.announce(words) }
    }

    /// Long enough to see where the piece stood, and then your turn again.
    private func putBack(_ new: State) {
        settle(new)
        work = Task { [pace] in
            try? await Task.sleep(for: pace / 2)
            guard !Task.isCancelled, let moment else { return }
            board.follow(Game(start: moment.before))
            board.movers = [moment.before.sideToMove]
        }
    }

    /// Plays a line on the board, each move with its arrow first.
    func show(_ line: [Move], from position: Position) {
        work?.cancel()
        board.movers = []
        state = .showing
        work = Task { [pace] in
            var game = Game(start: position)
            board.follow(game)
            for move in line {
                board.notes = .init(arrows: [move])
                try? await Task.sleep(for: pace)
                guard !Task.isCancelled, (try? game.play(move)) != nil else { return }
                board.follow(game)
                if game.outcome != nil { return }
                try? await Task.sleep(for: pace / 2)
                guard !Task.isCancelled else { return }
            }
        }
    }

    /// Returns once nothing moves any more.
    func settled() async { await work?.value }

    /// What to say about the last try.
    var words: String? {
        guard let moment else { return nil }
        func name(_ move: Move) -> String { moment.before.san(for: move) }
        switch state {
        case .off, .showing: return nil
        case .trying:
            return moment.before.sideToMove == .white
                ? String(localized: "White to move. Try your ideas on the board.") : String(localized: "Black to move. Try your ideas on the board.")
        case .checking: return String(localized: "Checking…")
        case .wrong(let move) where move == moment.played: return String(localized: "\(name(move)) is the move that was played. Try another.")
        case .wrong(let move): return String(localized: "\(name(move)) isn't it. Try again.")
        case .right(let move):
            guard let best = moment.line.first, best != move else { return String(localized: "\(name(move)) is the best move.") }
            return String(localized: "\(name(move)) is good. The best move is \(name(best)).")
        case .failed: return String(localized: "That move couldn't be checked. Try again.")
        }
    }
}
