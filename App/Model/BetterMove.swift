import BoardUI
import ChessCore
import Foundation
import Observation
import Review

/// Find a better move: the position before a key moment, your tries, what each of them is, hints, and the line that
/// would have been better.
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
        /// The mover's winning chance once the move was played.
        var playedChance: Double?
        /// What finding the best move earns: Brilliant, Strong or nothing.
        var praise: MoveLabel?
    }

    enum State: Equatable {
        case off
        case trying, checking
        /// Your move is on the board. If it loses five points or more, it stays until you take it back.
        case judged(TriedMove)
        /// The line is being played, or has been.
        case showing
        case failed
    }

    /// A position's best line, with its score.
    typealias Check = @Sendable (Position) async throws -> ScoredLine

    private(set) var state = State.off
    private(set) var moment: Moment?
    private(set) var hints: HintLadder?
    let board: BoardController
    @ObservationIgnored private let check: Check
    @ObservationIgnored private let pace: Duration
    @ObservationIgnored private var work: Task<Void, Never>?

    /// `pace` is how long each move of a line stays before the next.
    init(board: BoardController, pace: Duration = .milliseconds(1100), check: @escaping Check) {
        self.board = board
        self.pace = pace
        self.check = check
    }

    var isOn: Bool { state != .off }
    var verdict: TriedMove? { if case .judged(let tried) = state { tried } else { nil } }
    /// You've found it, or asked for it, so the words may name the better move.
    var isAnswered: Bool { verdict?.counts == true || state == .showing }
    var canTakeBack: Bool { verdict?.counts == false }
    var canHint: Bool {
        (state == .trying || state == .failed || canTakeBack) && (hints?.rung ?? 0) < 3 && moment?.line.isEmpty == false
    }
    var hintWords: String? { moment.flatMap { moment in hints?.words(in: moment.before) } }
    /// What the sentences and numbers about your try come from, where the board proves them.
    var explanation: Explanation? { verdict?.reason.map(Explanation.init) }
    /// The pin of the move you tried.
    var pin: (square: Square, label: MoveLabel)? {
        verdict.flatMap { tried in tried.name.label.map { (tried.move.to, $0) } }
    }

    /// Puts the position back and waits for your move.
    func begin(_ moment: Moment) {
        work?.cancel()
        self.moment = moment
        hints = nil
        yourTurn()
    }

    func stop() {
        work?.cancel()
        work = nil
        moment = nil
        hints = nil
        state = .off
        board.hint = nil
        board.movers = []
    }

    /// A move you made on the board.
    func tried(_ move: Move) {
        guard let moment, state == .trying || state == .failed else { return }
        work?.cancel()
        board.movers = []
        board.hint = nil
        // The best move's line is known, and a move that ends the game has nothing after it to look for.
        if move == moment.line.first { return settle(move, ScoredLine(score: moment.best, moves: Array(moment.line.dropFirst()))) }
        let after = moment.before.applying(move)
        if after.legalMoves().isEmpty { return settle(move, nil) }
        state = .checking
        work = Task { [check] in
            let line = try? await check(after)
            guard !Task.isCancelled else { return }
            if let line { settle(move, line) } else { putBack() }
        }
    }

    /// Takes your try off the board, so that you can try another.
    func takeBack() {
        guard canTakeBack else { return }
        work?.cancel()
        yourTurn()
    }

    /// A step more of help, about the position to solve.
    func hint() {
        guard let moment, canHint else { return }
        takeBack()
        if hints == nil { hints = HintLadder(moment.before, line: moment.line) } else { hints?.climb() }
        board.hint = hints?.boardHint
        if let hintWords { board.announce(hintWords) }
    }

    private func yourTurn() {
        guard let moment else { return }
        state = .trying
        board.follow(Game(start: moment.before))
        board.movers = [moment.before.sideToMove]
        board.hint = hints?.boardHint
    }

    private func settle(_ move: Move, _ line: ScoredLine?) {
        guard let moment else { return }
        var tried = TriedMove(moment.before, move, best: ScoredLine(score: moment.best, moves: moment.line), after: line,
                              played: moment.playedChance.map { (moment.played, $0) })
        if move == moment.line.first, let praise = moment.praise { tried.name = praise == .brilliant ? .brilliant : .strong }
        state = .judged(tried)
        if !tried.counts {
            // Sentences that would name the better move stay away, and their arrows with them.
            var notes = explanation?.shown(answered: false).notes ?? .init()
            if notes.arrows.isEmpty, let reply = tried.reply { notes.arrows = [reply] }
            board.notes = notes
        }
        if let words { board.announce(words) }
    }

    /// The move couldn't be checked. Long enough to see it, and then your turn again.
    private func putBack() {
        state = .failed
        if let words { board.announce(words) }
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
        board.hint = nil
        hints = nil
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
        switch state {
        case .off, .showing: return nil
        case .trying:
            return moment.before.sideToMove == .white
                ? String(localized: "White to move. Try your ideas on the board.") : String(localized: "Black to move. Try your ideas on the board.")
        case .checking: return String(localized: "Checking…")
        case .judged(let tried):
            var sentences = [String(localized: "\(CoachWording.title(tried, before: moment.before)).")]
            if let comparison = CoachWording.comparison(tried, played: moment.played, before: moment.before) { sentences.append(comparison) }
            if tried.counts, let best = moment.line.first, best != tried.move {
                sentences.append(String(localized: "The best move is \(moment.before.san(for: best))."))
            }
            return sentences.joined(separator: " ")
        case .failed: return String(localized: "That move couldn't be checked. Try again.")
        }
    }
}
