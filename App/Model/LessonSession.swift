import BoardUI
import ChessCore
import Lessons
import Observation
import Review

/// One lesson being worked through: a position at a time on its own board.
@MainActor
@Observable
final class LessonSession {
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
    var answer: Move? {
        guard case .find(let answers, _) = position?.task else { return nil }
        return answers.first.flatMap { Move(uci: $0) }
    }
    var canTakeBack: Bool {
        switch stage {
        case .alsoGood, .wrong: true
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
        board.face(start.sideToMove)
        board.restart(Game(start: start))
        board.onPlay = { [weak self] in self?.played($0) }
        yourTurn()
    }

    private func yourTurn() {
        tried = nil
        stage = .yourMove
        board.follow(Game(start: start))
        board.movers = [side]
        board.hint = hints?.boardHint
    }

    private func played(_ move: Move) {
        guard stage == .yourMove || stage == .failed, case .find(let answers, _) = position?.task else { return }
        work?.cancel()
        board.movers = []
        board.hint = nil
        if answers.contains(move.uci) {
            stage = .solved
            hear?([.solved])
            let count = index + 1
            saving = Task { [save] in await save(count) }
            return
        }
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
        board.follow(Game(start: start))
        board.movers = [side]
        board.hint = hints?.boardHint
    }
}
