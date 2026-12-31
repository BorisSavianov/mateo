import BoardUI
import ChessCore
import Foundation
import Observation
import Storage
import Training

/// What is stored about your practice.
struct Practice: Sendable {
    var attempts: [Attempt] = []
    var starts: [ChosenStart] = []
    /// Puzzles from your side of your games, the newest game first.
    var own: [PuzzleCard] = []
}

protocol PracticeStore: Sendable {
    func practice() async throws -> Practice
    func add(_ note: AttemptNote) async throws
    func chooseStart(_ rating: Int) async throws
}

private struct CollectionSource: PuzzleSource {
    let collection: PuzzleCollection
    var dailyList: [String] { collection.dailyList }
    func puzzles(rated ratings: ClosedRange<Int>) throws -> [String] { try collection.puzzles(rated: ratings) }
    func patterns(of puzzle: String) throws -> Set<String> { Set(try collection.patterns(of: puzzle)) }
    func contains(_ puzzle: String) throws -> Bool { try collection.puzzle(puzzle) != nil }
}

/// The Puzzles section: what comes next, today's puzzle, and what's waiting.
@MainActor
@Observable
final class PuzzlesModel {
    /// Everything the screen shows, worked out away from it.
    struct Overview: Sendable {
        var rating = 1200
        /// The rating once a puzzle has counted towards it.
        var ranked: Int?
        var needsStart = true
        var next: [PuzzleCard] = []
        var daily: PuzzleCard?
        /// Whether today's puzzle was solved, or nil if you haven't tried it.
        var dailySolved: Bool?
        var own: [PuzzleCard] = []
        var missed: [PuzzleCard] = []
    }

    private(set) var overview: Overview?
    private(set) var session: PuzzleSession?
    /// The app asks for a rating to start at before your very first puzzle.
    var asksStart = false
    private(set) var failed = false
    /// Who is to move in the puzzle on the board while no session is running.
    private(set) var shown: Side?
    let hasCollection: Bool
    let board = BoardController()
    @ObservationIgnored var hear: (@MainActor ([BoardSound]) -> Void)?
    /// Told the rating once a puzzle has counted towards it, for Game Center.
    @ObservationIgnored var onRated: (@MainActor (Int) -> Void)?

    @ObservationIgnored private let collection: PuzzleCollection?
    @ObservationIgnored private let store: any PracticeStore
    @ObservationIgnored private let today: @Sendable () -> LocalDay
    @ObservationIgnored private let rest: Duration
    @ObservationIgnored private let check: BetterMove.Check?
    @ObservationIgnored private var wanted: Kind?
    /// Told when a sitting is left, so that the engine's memory can come back.
    @ObservationIgnored var onLeft: (@MainActor () async -> Void)?

    enum Kind: Sendable { case ten, daily, own, missed }

    init(collection: PuzzleCollection?, store: any PracticeStore, rest: Duration = .milliseconds(600),
         today: @escaping @Sendable () -> LocalDay = { LocalDay(Date(), in: .current) }, check: BetterMove.Check? = nil) {
        self.check = check
        self.collection = collection
        self.store = store
        self.rest = rest
        self.today = today
        hasCollection = collection?.isEmpty == false
        board.movers = []
    }

    func refresh() async {
        do {
            let practice = try await store.practice(), kept = overview?.next ?? []
            overview = try await Self.work(practice, collection, today(), kept: kept)
            failed = false
            if let ranked = overview?.ranked { onRated?(ranked) }
        } catch {
            failed = true
        }
        if session == nil { showNext() }
    }

    /// The next position is already on the board.
    private func showNext() {
        guard let card = overview?.next.first ?? overview?.daily ?? overview?.own.first ?? overview?.missed.first,
              let puzzle = try? PuzzleSolving(fen: card.fen, line: card.line, opponentMovesFirst: card.opponentMovesFirst) else { return shown = nil }
        var game = Game(start: puzzle.start)
        if let opening = puzzle.opening { try? game.play(opening) }
        shown = puzzle.position.sideToMove
        board.face(puzzle.position.sideToMove)
        board.follow(game)
    }

    @concurrent private static func work(_ practice: Practice, _ collection: PuzzleCollection?, _ today: LocalDay, kept: [PuzzleCard]) async throws -> Overview {
        let history = RatingHistory(attempts: practice.attempts, starts: practice.starts), tried = Set(practice.attempts.map(\.puzzle))
        var overview = Overview()
        overview.rating = Int(history.current.rating.rounded())
        overview.ranked = history.points.isEmpty ? nil : overview.rating
        overview.needsStart = ChosenStart.isNeeded(starts: practice.starts, attempts: practice.attempts)
        func card(_ id: String, _ kind: Attempt.Kind) throws -> PuzzleCard? {
            if let own = practice.own.first(where: { $0.id == id }) {
                return PuzzleCard(id: id, fen: own.fen, line: own.line, opponentMovesFirst: false, kind: kind)
            }
            return try collection?.puzzle(id).map {
                PuzzleCard(id: id, fen: $0.fen, line: $0.moves, opponentMovesFirst: true, rating: $0.rating, deviation: $0.deviation, patterns: $0.patterns, kind: kind)
            }
        }
        if let collection, !collection.isEmpty {
            let source = CollectionSource(collection: collection)
            // The one on the board stays there until you've tried it.
            if kept.count == 10, !kept.contains(where: { tried.contains($0.id) }) {
                overview.next = kept
            } else {
                var random = SystemRandomNumberGenerator()
                overview.next = try PuzzleChoice.nextTen(rating: history.current.rating, tried: tried, after: practice.attempts.last?.puzzle, from: source, using: &random)
                    .compactMap { try card($0, .session) }
            }
            overview.daily = try PuzzleChoice.daily(on: today, from: source).flatMap { try card($0, .daily) }
            overview.dailySolved = practice.attempts.first { $0.puzzle == overview.daily?.id }?.solved
            for due in try MissedPuzzles.due(on: today, attempts: practice.attempts, own: practice.own.map(\.id), from: source) {
                if due.since == nil { overview.own += [try card(due.puzzle, .own)].compactMap(\.self) }
                else { overview.missed += [try card(due.puzzle, .again)].compactMap(\.self) }
            }
        } else {
            struct Nothing: PuzzleSource {
                var dailyList: [String] { [] }
                func puzzles(rated ratings: ClosedRange<Int>) -> [String] { [] }
                func patterns(of puzzle: String) -> Set<String> { [] }
                func contains(_ puzzle: String) -> Bool { false }
            }
            for due in try MissedPuzzles.due(on: today, attempts: practice.attempts, own: practice.own.map(\.id), from: Nothing()) {
                if due.since == nil { overview.own += [try card(due.puzzle, .own)].compactMap(\.self) }
                else { overview.missed += [try card(due.puzzle, .again)].compactMap(\.self) }
            }
        }
        return overview
    }

    // MARK: Sessions

    func cards(_ kind: Kind) -> [PuzzleCard] {
        guard let overview else { return [] }
        return switch kind {
        case .ten: overview.next
        case .daily: overview.dailySolved == nil ? overview.daily.map { [$0] } ?? [] : []
        case .own: overview.own
        case .missed: overview.missed
        }
    }

    func start(_ kind: Kind) {
        let cards = cards(kind)
        guard !cards.isEmpty else { return }
        // Puzzles from your own games are never rated, so they need no start.
        if overview?.needsStart == true, kind == .ten || kind == .daily {
            wanted = kind
            asksStart = true
            return
        }
        begin(cards)
    }

    /// Ten of a theme near your rating. Nothing about them is stored, so your rating and history stay as they are.
    func practise(_ theme: String) async {
        if overview == nil { await refresh() }
        guard let collection, let overview else { return }
        var spread = 100, ids: [String] = []
        repeat {
            ids = (try? collection.puzzles(themed: theme, rated: overview.rating - spread...overview.rating + spread)) ?? []
            spread += 100
        } while ids.count < 10 && spread <= 3000
        let cards = ids.shuffled().prefix(10).compactMap { id -> PuzzleCard? in
            guard let puzzle = try? collection.puzzle(id) else { return nil }
            return PuzzleCard(id: id, fen: puzzle.fen, line: puzzle.moves, opponentMovesFirst: true, rating: puzzle.rating,
                              deviation: puzzle.deviation, patterns: puzzle.patterns, kind: .session, isPractice: true)
        }
        guard !cards.isEmpty else { return }
        begin(cards)
    }

    private func begin(_ cards: [PuzzleCard]) {
        let session = PuzzleSession(cards, board: board, rest: rest, check: check) { [weak self] in await self?.note($0) }
        session.hear = { [weak self] in self?.hear?($0) }
        self.session = session
    }

    func chooseStart(_ rating: Int) async {
        asksStart = false
        do { try await store.chooseStart(rating) } catch { return failed = true }
        overview?.next = [] // chosen for another rating
        await refresh()
        if let wanted { start(wanted) }
        wanted = nil
    }

    func leave() async {
        session?.leave()
        session = nil
        await onLeft?()
        await refresh()
    }

    /// Saves the attempt and works out what it did to the rating.
    private func note(_ note: AttemptNote) async -> RatingChange? {
        guard !note.card.isPractice else { return nil }
        do {
            try await store.add(note)
            guard note.card.kind == .session || note.card.kind == .daily else { return nil }
            let practice = try await store.practice()
            guard let point = RatingHistory(attempts: practice.attempts, starts: practice.starts).points.last(where: { $0.attempt.puzzle == note.card.id }) else { return nil }
            let change = RatingChange(before: Int(point.before.rating.rounded()), after: Int(point.after.rating.rounded()))
            onRated?(change.after)
            return change
        } catch {
            failed = true
            return nil
        }
    }
}
