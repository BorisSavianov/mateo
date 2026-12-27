import ChessCore
import Foundation
import Observation
import Review
import Storage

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

    private(set) var state = State.loading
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

    @ObservationIgnored private let database: GameDatabase?
    @ObservationIgnored private let names: OpeningNames?
    @ObservationIgnored private let tools: @Sendable () async throws -> ReviewTools
    @ObservationIgnored private var level = [Level.unknown, Level.unknown]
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
    }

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
        // A screen that has gone cuts the reading short. The next one reads again.
        guard !Task.isCancelled else { return }
        record = stored.flatMap { $0 } ?? record
        line = ReviewedLine(record)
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
            level = ReviewLevels.levels(of: record, entered: entered.flatMap { $0 })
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
