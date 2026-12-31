import BoardUI
import ChessCore
import Lessons
import Observation
import Review

/// One lesson being worked through: a position at a time on its own board.
@MainActor
@Observable
final class LessonSession: Identifiable {
    enum Stage: Equatable {
        case yourMove, checking, solved
        /// As good a move as any, though not what the lesson is after. It stays until you take it back.
        case alsoGood
        case wrong(TriedMove)
        case thrown
        case finished
        /// The move couldn't be checked.
        case failed
    }

    let lesson: Lesson
    private(set) var index: Int
    private(set) var stage = Stage.yourMove
    private(set) var hints: HintLadder?
    /// The move judged last, for its name.
    private(set) var tried: TriedMove?
    /// The position to solve.
    private(set) var start = Position.start
    let board: BoardController
    /// The position played out so far, up to your turn.
    @ObservationIgnored private var game = Game()

    @ObservationIgnored private let check: BetterMove.Check
    @ObservationIgnored private let rest: Duration
    @ObservationIgnored private let save: @MainActor (Int) async -> Void
    @ObservationIgnored private var work: Task<Void, Never>?
    /// Apart from `work`, which leaving cancels.
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored var hear: (@MainActor ([BoardSound]) -> Void)?

    /// `save` is told how many positions are now solved. `rest` is how long a move stays before the board moves by itself.
    init(_ lesson: Lesson, from: Int, board: BoardController, check: @escaping BetterMove.Check,
         rest: Duration = .milliseconds(600), save: @escaping @MainActor (Int) async -> Void) {
        self.lesson = lesson
        self.board = board
        self.check = check
        self.rest = rest
        self.save = save
        index = from
        show()
    }

    var position: LessonPosition? { lesson.positions.indices.contains(index) ? lesson.positions[index] : nil }
    var side: Side { start.sideToMove }
    var goal: LessonPosition.Goal? {
        guard case .playOut(let goal) = position?.task else { return nil }
        return goal
    }
    var answer: Move? {
        guard case .find(let answers, _) = position?.task else { return nil }
        return answers.first.flatMap { Move(uci: $0) }
    }
    var canTakeBack: Bool {
        switch stage {
        case .alsoGood, .wrong, .thrown: true
        default: false
        }
    }
    var canHint: Bool { answer != nil && (stage == .yourMove || stage == .failed || canTakeBack) && (hints?.rung ?? 0) < 3 }
    var hintWords: String? { hints?.words(in: start) }

    func next() {
        guard stage == .solved else { return }
        index += 1
        show()
    }

    /// Takes your try off the board, so that you can try another.
    func takeBack() {
        guard canTakeBack else { return }
        work?.cancel()
        yourTurn()
    }

    /// A step more of help toward the first answer.
    func showHint() {
        guard canHint, let answer else { return }
        takeBack()
        if hints == nil { hints = HintLadder(start, line: [answer]) } else { hints?.climb() }
        board.hint = hints?.boardHint
        if let hintWords { board.announce(hintWords) }
    }

    func leave() {
        work?.cancel()
        board.onPlay = nil
        board.movers = []
    }

    /// Returns once nothing moves any more.
    func settled() async {
        await work?.value
        await saving?.value
    }

    private func show() {
        work?.cancel()
        hints = nil
        tried = nil
        guard let position, let start = try? Position(fen: position.fen) else {
            stage = .finished
            board.movers = []
            return
        }
        self.start = start
        game = Game(start: start)
        board.face(start.sideToMove)
        board.restart(Game(start: start))
        board.onPlay = { [weak self] in self?.played($0) }
        yourTurn()
    }

    private func yourTurn() {
        tried = nil
        stage = .yourMove
        board.follow(game)
        board.movers = [side]
        board.hint = hints?.boardHint
    }

    private func played(_ move: Move) {
        guard stage == .yourMove || stage == .failed else { return }
        work?.cancel()
        board.movers = []
        board.hint = nil
        if let goal { return playedOn(goal, board.game) }
        guard case .find(let answers, _) = position?.task else { return }
        if answers.contains(move.uci) { return solve() }
        stage = .checking
        work = Task { [check, start] in
            do {
                let best = try await check(start)
                let after = start.applying(move)
                let line = after.legalMoves().isEmpty ? nil : try await check(after)
                guard !Task.isCancelled else { return }
                settle(TriedMove(start, move, best: best, after: line))
            } catch {
                guard !Task.isCancelled else { return }
                await putBack()
            }
        }
    }

    private func solve() {
        stage = .solved
        board.movers = []
        hear?([.solved])
        let count = index + 1
        saving = Task { [save] in await save(count) }
    }

    /// Your move while a position is played out: judged, then answered by the best reply.
    private func playedOn(_ goal: LessonPosition.Goal, _ moved: Game) {
        stage = .checking
        let side = side
        work = Task { [check, rest] in
            do {
                let line = moved.outcome == nil ? try await check(moved.position) : nil
                guard !Task.isCancelled else { return }
                var playOut = PlayOut(goal: goal, side: side)
                let chance = Self.chance(of: side, line, moved)
                switch playOut.judge(moved, chance: chance) {
                case .reached: return solve()
                case .thrown: return throwAway(line?.moves.first)
                case .goOn: break
                }
                try await Task.sleep(for: rest)
                var answered = moved
                guard let reply = line?.moves.first, (try? answered.play(reply)) != nil else { return await putBack() }
                board.follow(answered)
                // The same chance: the line it came from has this reply in it.
                switch playOut.judge(answered, chance: chance) {
                case .reached: solve()
                case .thrown: throwAway(nil)
                case .goOn:
                    game = answered
                    yourTurn()
                }
            } catch {
                guard !Task.isCancelled else { return }
                await putBack()
            }
        }
    }

    /// Your winning chance, out of 100.
    private static func chance(of side: Side, _ line: ScoredLine?, _ game: Game) -> Double {
        if let line { return line.score.winningChance(for: side) }
        guard let outcome = game.outcome else { return 50 }
        return outcome.result == .draw ? 50 : outcome.result == (side == .white ? .white : .black) ? 100 : 0
    }

    private func throwAway(_ reply: Move?) {
        stage = .thrown
        hear?([.wrong])
        board.notes = reply.map { .init(arrows: [$0]) }
    }

    private func settle(_ judged: TriedMove) {
        tried = judged
        stage = judged.counts ? .alsoGood : .wrong(judged)
        hear?([.wrong])
        guard !judged.counts else { return }
        // Sentences that would name the better move stay away, and their arrows with them.
        var notes = judged.reason.map(Explanation.init)?.shown(answered: false).notes ?? .init()
        if notes.arrows.isEmpty, let reply = judged.reply { notes.arrows = [reply] }
        board.notes = notes
    }

    /// Long enough to see the move, and then your turn again.
    private func putBack() async {
        stage = .failed
        try? await Task.sleep(for: rest)
        guard !Task.isCancelled else { return }
        board.follow(game)
        board.movers = [side]
        board.hint = hints?.boardHint
    }
}
