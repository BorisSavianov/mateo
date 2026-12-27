import BoardUI
import ChessCore
import Observation
import SwiftUI
import Training

/// A puzzle ready to be shown, from the collection or from one of your games.
struct PuzzleCard: Identifiable, Hashable, Sendable {
    let id: String
    let fen: String
    let line: String
    /// Puzzles of the collection begin with the opponent's move. Those from your games don't.
    let opponentMovesFirst: Bool
    var rating: Int?
    var deviation: Int?
    var patterns: [String] = []
    let kind: Attempt.Kind
}

/// What an attempt records. The database adds its stamp and the day.
struct AttemptNote: Sendable, Hashable {
    let card: PuzzleCard
    let solved: Bool
    let wrong: String?
    let milliseconds: Int
}

/// The puzzle rating before and after a rated attempt.
struct RatingChange: Sendable, Hashable {
    let before: Int
    let after: Int
}

/// One sitting: ten puzzles, today's, or those that are due.
@MainActor
@Observable
final class PuzzleSession {
    enum Stage: Equatable {
        /// The opponent's move is being shown, or a reply.
        case waiting
        case yourMove
        /// That wasn't it. The board goes back, and you can try again.
        case wrong
        case solved
        /// You asked for the solution.
        case shown
        /// The last puzzle is behind you.
        case finished
    }

    let cards: [PuzzleCard]
    /// true solved, false missed, nil still to come.
    private(set) var results: [Bool?]
    private(set) var index = 0
    private(set) var stage = Stage.waiting
    private(set) var you = Side.white
    private(set) var change: RatingChange?
    /// The rating when the session began and after its latest rated puzzle.
    private(set) var whole: RatingChange?
    /// The solution in words, once the puzzle is over.
    private(set) var solution: [String] = []
    let board: BoardController

    @ObservationIgnored private var solving: PuzzleSolving?
    @ObservationIgnored private var game = Game()
    @ObservationIgnored private var moving: Task<Void, Never>?
    @ObservationIgnored private var since = ContinuousClock.now
    @ObservationIgnored private var noted = false
    /// How long the board rests before it moves by itself.
    @ObservationIgnored private let rest: Duration
    @ObservationIgnored private let note: @MainActor (AttemptNote) async -> RatingChange?
    @ObservationIgnored var hear: (@MainActor ([BoardSound]) -> Void)?

    init(_ cards: [PuzzleCard], board: BoardController, rest: Duration = .milliseconds(600), note: @escaping @MainActor (AttemptNote) async -> RatingChange?) {
        self.cards = cards
        self.board = board
        self.rest = rest
        self.note = note
        results = Array(repeating: nil, count: cards.count)
        begin()
    }

    var card: PuzzleCard? { cards.indices.contains(index) ? cards[index] : nil }
    var isOver: Bool { stage == .solved || stage == .shown }
    var solvedCount: Int { results.count { $0 == true } }

    func next() {
        guard isOver else { return }
        index += 1
        begin()
    }

    func leave() {
        moving?.cancel()
        board.onPlay = nil
        board.movers = []
    }

    /// Plays the rest of the line. It counts as missed, unless you had already missed or solved it.
    func showSolution() {
        guard stage == .yourMove || stage == .wrong || stage == .waiting, solving != nil else { return }
        moving?.cancel()
        board.follow(game)
        let rest = solving?.showSolution() ?? []
        settle()
        stage = .shown
        play(rest)
    }

    /// The whole line once more, from the beginning.
    func lookAgain() {
        guard isOver, let solving else { return }
        moving?.cancel()
        let line = solving.opening.map { [$0] } ?? []
        game = Game(start: solving.start)
        board.follow(game)
        play(line + whole(line: solving))
    }

    // MARK: Playing

    private func begin() {
        moving?.cancel()
        solution = []
        change = nil
        noted = false
        while let card {
            if let solving = try? PuzzleSolving(fen: card.fen, line: card.line, opponentMovesFirst: card.opponentMovesFirst) {
                show(solving)
                return
            }
            index += 1 // a damaged one is passed over
        }
        solving = nil
        stage = .finished
        board.movers = []
    }

    private func show(_ solving: PuzzleSolving) {
        self.solving = solving
        you = solving.position.sideToMove
        game = Game(start: solving.start)
        board.movers = []
        board.face(you)
        board.restart(game)
        board.onPlay = { [weak self] in self?.played($0) }
        stage = .waiting
        guard let opening = solving.opening else { return yourTurn() }
        moving = Task { [weak self, rest] in
            try? await Task.sleep(for: rest)
            guard !Task.isCancelled, let self else { return }
            add(opening)
            yourTurn()
        }
    }

    private func yourTurn() {
        if !noted { since = .now }
        board.movers = [you]
        stage = .yourMove
    }

    private func played(_ move: Move) {
        guard let answer = solving?.play(move) else { return }
        switch answer {
        case .ignored:
            board.follow(game)
        case .right(let reply):
            try? game.play(move)
            board.movers = []
            stage = .waiting
            moving = Task { [weak self, rest] in
                try? await Task.sleep(for: rest)
                guard !Task.isCancelled, let self else { return }
                add(reply)
                yourTurn()
            }
        case .solved:
            try? game.play(move)
            hear?([.solved])
            settle()
            stage = .solved
        case .wrong:
            hear?([.wrong])
            settle()
            board.movers = []
            stage = .wrong
            moving = Task { [weak self, rest] in
                try? await Task.sleep(for: rest)
                guard !Task.isCancelled, let self else { return }
                board.follow(game)
                board.movers = [you]
            }
        }
    }

    private func add(_ move: Move) {
        try? game.play(move)
        board.follow(game)
    }

    private func play(_ moves: [Move]) {
        board.movers = []
        moving = Task { [weak self, rest] in
            for move in moves {
                try? await Task.sleep(for: rest)
                guard !Task.isCancelled, let self else { return }
                add(move)
            }
        }
    }

    /// Writes the attempt once, at the first wrong move, when solved, or when the solution is shown.
    private func settle() {
        if solving?.isOver == true {
            board.movers = []
            solution = solving.map(words) ?? []
        }
        guard !noted, let card, let verdict = solving?.verdict else { return }
        noted = true
        results[index] = verdict.solved
        let place = index, time = Int((ContinuousClock.now - since) / .milliseconds(1))
        Task {
            guard let change = await note(AttemptNote(card: card, solved: verdict.solved, wrong: verdict.wrong, milliseconds: max(time, 0))) else { return }
            if index == place { self.change = change }
            whole = RatingChange(before: whole?.before ?? change.before, after: change.after)
        }
    }

    /// The stored line from your first move on. A quicker mate of yours isn't in it.
    private func whole(line solving: PuzzleSolving) -> [Move] {
        guard let card else { return [] }
        return card.line.split(separator: " ").compactMap { Move(uci: $0) }.dropFirst(solving.opening == nil ? 0 : 1).map { $0 }
    }

    private func words(_ solving: PuzzleSolving) -> [String] {
        var position = solving.opening.map(solving.start.applying) ?? solving.start
        return whole(line: solving).map { move in
            defer { position = position.applying(move) }
            return position.san(for: move)
        }
    }
}
