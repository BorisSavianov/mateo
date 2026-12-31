import ChessCore
import Foundation
import Observation
import Review
import Storage
import Training

/// One game's review while its screen is open: it runs it, saves it as it goes, and says how far it has come.
@MainActor
@Observable
final class ReviewModel {
    enum State: Equatable {
        case loading, running, finished, failed
        case stopped(Pause)
    }
    /// Why a review isn't going on.
    enum Pause: Equatable {
        /// You pressed Stop.
        case you
        /// A game of yours is on, and it goes first.
        case game
        /// The app isn't in front, or the screen is closed.
        case away
        /// The device is very hot.
        case hot
    }

    private(set) var state = State.loading {
        didSet { if (state == .running) != (oldValue == .running) { onRunning?(state == .running) } }
    }
    /// Told when the work begins and when it stops or ends.
    @ObservationIgnored var onRunning: ((Bool) -> Void)?
    private(set) var record: GameRecord
    private(set) var line: ReviewedLine
    private(set) var figures = ReviewFigures()
    /// What the figures so far say: every move whose two positions are done.
    private(set) var review: GameReview?
    /// The moves as they're written, such as `Nxb5`.
    private(set) var notation: [String] = []
    private(set) var opening: String?
    /// The review goes more slowly, because the device is hot.
    private(set) var isSlow = false

    /// Your lines beside the game.
    private(set) var variations: Variations
    /// Why each slip was bad and each strong move good, by half-move, where the board proves it.
    @ObservationIgnored private var reasons: (scores: Int, key: Int, found: [Int: Explanation]) = (0, 0, [:])

    @ObservationIgnored private let database: GameDatabase?
    @ObservationIgnored private let names: OpeningNames?
    @ObservationIgnored private let tools: @Sendable () async throws -> ReviewTools
    @ObservationIgnored private(set) var level = [Level.unknown, Level.unknown]
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var saved: ContinuousClock.Instant?
    /// Something asked for a pause before the review had been read.
    @ObservationIgnored private var held: Pause?

    init(record: GameRecord, database: GameDatabase?, names: OpeningNames?,
         tools: @escaping @Sendable () async throws -> ReviewTools) {
        self.record = record
        self.database = database
        self.names = names
        self.tools = tools
        line = ReviewedLine(record)
        variations = Variations(record)
        you = record.you
    }

    /// The side that was yours. In an imported game it can come from the name you said is you.
    private(set) var you: Side?

    var moveCount: Int { line.moves.count }
    /// How many half-moves have their labels.
    var done: Int { review?.moves.count ?? 0 }
    /// Every position has its score, so the second pass is under way or done.
    var hasFirstPass: Bool { figures.scores.count == moveCount + 1 }

    /// Reads what is stored of this review and goes on with it.
    func load() async {
        guard state == .loading else { return }
        let stored = try? await database?.game(record.id)
        let entered = try? await database?.chessComRating()
        let estimate = (try? await database?.strengthRows()).flatMap { $0 }.flatMap { StrengthEstimate($0).rating }
        let listed = try? await database?.libraryGame(record.id)
        // A screen that has gone cuts the reading short. The next one reads again.
        guard !Task.isCancelled else { return }
        record = stored.flatMap { $0 } ?? record
        you = record.you ?? listed.flatMap { $0 }?.you
        line = ReviewedLine(record)
        variations = Variations(record)
        var position = line.start, written: [String] = []
        for move in line.moves {
            written.append(position.san(for: move))
            position = position.applying(move)
        }
        notation = written
        opening = names.flatMap { try? $0.name(of: line.game(through: line.moves.count))?.name }
        if let kept = record.reviewToGoOnWith {
            level = kept.level
            figures = ReviewFigures(kept, of: line)
        } else {
            level = ReviewLevels.levels(of: record, yours: entered.flatMap { $0 } ?? estimate)
        }
        derive()
        if figures.isComplete(moves: moveCount) {
            state = .finished
        } else if let held {
            state = .stopped(held)
        } else {
            resume()
        }
    }

    /// Goes on from where it stopped.
    func resume() {
        held = nil
        switch state {
        case .running, .finished: return
        case .loading, .stopped, .failed: break
        }
        state = .running
        // One run at a time: the one before may still be closing its engines.
        run = Task { [previous = run] in
            await previous?.value
            await perform()
        }
    }

    /// Stops within a tenth of a second, saves, and gives the memory back.
    func pause(_ reason: Pause) async {
        if state == .loading { held = reason }
        guard state == .running else { return }
        state = .stopped(reason)
        run?.cancel()
        await run?.value
        keep()
        await saving?.value
    }

    /// Goes on after a pause that has passed, if it was for `reason`.
    func resume(after reason: Pause) {
        if held == reason { held = nil }
        if state == .stopped(reason) { resume() }
    }

    func temperature(_ state: ProcessInfo.ThermalState) async {
        isSlow = state == .serious || state == .critical
        if state == .critical { await pause(.hot) }
    }

    /// Returns once everything so far is saved.
    func finishSaving() async { await saving?.value }

    private func perform() async {
        var opened: ReviewTools?
        do {
            try Task.checkCancellation()
            let made = try await tools()
            opened = made
            let names = names
            let work = ReviewRun(start: line.start, moves: line.moves, levels: level, engine: made.engine,
                                 players: made.players, inOpeningList: { names?.contains($0) == true })
            let finished = try await work.finish(figures) { [weak self] figures in await self?.take(figures) }
            take(finished)
            keep()
            state = .finished
        } catch {
            // A stop isn't a failure, and its reason is already shown.
            if !Task.isCancelled {
                keep()
                state = .failed
            }
        }
        await opened?.close()
    }

    // MARK: Why

    /// What there is to say about the move before a position.
    func explanation(at place: Int) -> Explanation? {
        // Worked out when it's first asked for, and again once there are more figures.
        if reasons.scores != figures.scores.count || reasons.key != figures.key.count, let review {
            let all = review.reasons(for: figures.input(start: line.start, moves: line.moves))
            reasons = (figures.scores.count, figures.key.count, all.mapValues { Explanation($0) })
        }
        return reasons.found[place]
    }

    func label(at place: Int) -> MoveLabel? { place > 0 && place <= done ? review?.moves[place - 1].label : nil }

    /// Whether the move was a slip, so that there is a better one to look for.
    func isSlip(_ place: Int) -> Bool {
        switch label(at: place) {
        case .inaccuracy, .mistake, .blunder, .missedWin: true
        default: false
        }
    }

    /// The best line from the position before a move, the deeper one where there is one.
    func bestLine(at place: Int) -> [Move] {
        figures.key[place]?.first?.moves ?? (figures.lines.indices.contains(place - 1) ? figures.lines[place - 1] : [])
    }

    func moment(at place: Int) -> BetterMove.Moment? {
        guard isSlip(place), let best = figures.scores[place - 1]?.best, let first = figures.lines[place - 1].first else { return nil }
        // The first pass's own line is the measure, as it was for the label.
        let deeper = bestLine(at: place)
        var moment = BetterMove.Moment(before: line.positions[place - 1], played: line.moves[place - 1],
                                       line: deeper.first == first ? deeper : figures.lines[place - 1], best: best)
        moment.playedChance = review?.moves[place - 1].after
        if figures.found.indices.contains(place - 1), figures.found[place - 1].count == 2 {
            moment.praise = figures.input(start: line.start, moves: line.moves).praise(for: first, at: place, found: figures.found[place - 1][1])
        }
        return moment
    }

    /// Of a good move, how many find it. Of a slip, how many find the best one.
    func howOften(at place: Int) -> String? {
        guard figures.found.indices.contains(place - 1), figures.found[place - 1].count == 2, let label = label(at: place) else { return nil }
        let yours = you.map { $0 == line.positions[place - 1].sideToMove } ?? false
        switch label {
        case .brilliant, .strong: return HowOften.words(figures.found[place - 1][0], best: false, yours: yours)
        case .inaccuracy, .mistake, .blunder, .missedWin: return HowOften.words(figures.found[place - 1][1], best: true, yours: yours)
        case .best, .opening: return nil
        }
    }

    // MARK: Your lines

    func keep(_ change: LineWalk.Change) async {
        guard let database else { return }
        switch change {
        case .added(let line): try? await database.addVariation(record.id, line)
        case .removed(let line): try? await database.removeVariation(record.id, line)
        }
        if let new = try? await database.game(record.id) { variations = Variations(new) }
    }

    private func take(_ new: ReviewFigures) {
        figures = new
        derive()
        if saved.map({ ContinuousClock.now - $0 >= .seconds(1) }) ?? true { keep() }
    }

    private func derive() {
        let names = names
        review = try? GameReview(figures.input(start: line.start, moves: line.moves), inOpeningList: { names?.contains($0) == true })
    }

    /// Saves what there is, one save after the other. A save isn't stopped when the review is.
    private func keep() {
        saved = .now
        guard let database, !figures.scores.isEmpty else { return }
        let review = figures.stored(of: record, level: level), id = record.id
        saving = Task { [previous = saving] in
            await previous?.value
            try? await database.saveReview(review, of: id)
        }
    }
}
