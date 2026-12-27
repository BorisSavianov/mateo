import ChessCore
import Foundation
import Testing
@testable import Review

private func key(_ position: Position) -> String { position.fen.split(separator: " ").prefix(4).joined(separator: " ") }

/// The position after these moves from the start.
private func after(_ text: String) -> Position {
    moves(text).reduce(Position.start) { $0.applying($1) }
}

/// An engine that answers from a table, and otherwise gives the first legal moves a small, level score.
/// It remembers what it was asked, and can take a different time over each question.
private actor FakeEngine: ReviewEngine {
    struct Search: Hashable {
        let position: String
        let count, nodes: Int
    }

    private let table: [String: [ScoredLine]]
    private let uneven: Bool
    private(set) var searches: [Search] = []
    private(set) var mostAtOnce = 0
    private var running = 0

    init(_ table: [String: [ScoredLine]] = [:], uneven: Bool = false) {
        self.table = table
        self.uneven = uneven
    }

    func lines(of position: Position, count: Int, nodes: Int) async throws -> [ScoredLine] {
        searches.append(Search(position: key(position), count: count, nodes: nodes))
        running += 1
        mostAtOnce = max(mostAtOnce, running)
        defer { running -= 1 }
        if uneven { try await Task.sleep(for: .microseconds(Int.random(in: 0...3000))) } else { await Task.yield() }
        try Task.checkCancellation()
        if let lines = table[key(position)] { return Array(lines.prefix(count)) }
        return position.legalMoves().prefix(count).enumerated().map { index, move in
            ScoredLine(score: Score(centipawns: 20 - 10 * index, for: position.sideToMove), moves: playedOut(position, from: move))
        }
    }

    /// The move and eleven more, so that a line is as long as it may be stored.
    private func playedOut(_ position: Position, from first: Move) -> [Move] {
        var moves = [first], position = position.applying(first)
        while moves.count < 14, let next = position.legalMoves().first {
            moves.append(next)
            position = position.applying(next)
        }
        return moves
    }
}

private struct FakePlayers: ReviewPlayers {
    var chance = 0.2

    func chances(after positions: [Position], player: Int, opponent: Int) async throws -> [Move: Double] {
        let moves = positions.last!.legalMoves()
        return Dictionary(uniqueKeysWithValues: moves.map { ($0, chance) })
    }
}

/// The figures as they were handed over, one after the other.
private actor Reports {
    private(set) var all: [ReviewFigures] = []
    private var stop: (after: Int, task: Task<ReviewFigures, any Error>)?

    func add(_ figures: ReviewFigures) { all.append(figures) }
}

private let mate = moves("e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7")

/// Black's third move lets White mate in one, when another would have held.
private let scholar: [String: [ScoredLine]] = [
    key(after("e2e4 e7e5 f1c4 b8c6 d1h5")): [
        ScoredLine(score: .centipawns(30), moves: [move("g7g6"), move("h5f3"), move("g8f6")]),
        ScoredLine(score: .centipawns(400), moves: [move("d8e7")]),
    ],
    key(after("e2e4 e7e5 f1c4 b8c6 d1h5 g8f6")): [
        ScoredLine(score: .mate(1), moves: [move("h5f7")]),
        ScoredLine(score: .centipawns(100), moves: [move("h5d1")]),
    ],
    key(after("e2e4 e7e5 f1c4 b8c6 d1h5 g7g6")): [
        ScoredLine(score: .centipawns(30), moves: [move("h5f3")]),
        ScoredLine(score: .centipawns(10), moves: [move("h5d1")]),
    ],
    key(after("e2e4 e7e5 f1c4 b8c6 d1h5 g7g6 h5f3")): [
        ScoredLine(score: .centipawns(30), moves: [move("g8f6")]),
        ScoredLine(score: .centipawns(500), moves: [move("d8e7")]),
    ],
]

private func run(_ engine: FakeEngine, moves: [Move] = mate, width: Int = 4, players: FakePlayers = FakePlayers()) -> ReviewRun {
    var settings = ReviewSettings()
    settings.width = width
    return ReviewRun(start: .start, moves: moves, levels: [1230, 1080], settings: settings, engine: engine, players: players)
}

@Suite struct RunTests {
    @Test func worksOutEveryFigureOfAGame() async throws {
        let engine = FakeEngine(scholar)
        let figures = try await run(engine).finish()
        #expect(figures.scores.count == 8 && figures.lines.count == 8 && figures.found.count == 7)
        // Scores are kept from White's side, and there is none where the game is over.
        #expect(figures.scores[5] == PositionScore(best: .centipawns(30), second: .centipawns(400)))
        #expect(figures.scores[6] == PositionScore(best: .mate(1), second: .centipawns(100)))
        #expect(figures.scores[7] == nil && figures.lines[7] == [])
        #expect(figures.found == Array(repeating: [200, 200], count: 7))
        // The slip and the mate that punishes it are key moments, with lines from the position before each.
        #expect(figures.key.keys.sorted() == [6, 7])
        #expect(figures.key[6]?.first?.score == .centipawns(30))
        #expect(figures.puzzles != nil)
        #expect(figures.isComplete(moves: mate.count))
    }

    @Test func searchesEveryPositionOnceAndTheKeyMomentsMoreDeeply() async throws {
        let engine = FakeEngine(scholar)
        _ = try await run(engine).finish()
        let searches = await engine.searches
        let first = searches.filter { $0.nodes == 300_000 && $0.count == 2 }
        #expect(first.count == Set(first.map(\.position)).count)
        let deeper = searches.filter { $0.nodes == 3_000_000 }
        #expect(Set(deeper.map(\.position)) == [key(after("e2e4 e7e5 f1c4 b8c6 d1h5")), key(after("e2e4 e7e5 f1c4 b8c6 d1h5 g8f6"))])
        #expect(deeper.count == 2 && deeper.allSatisfy { $0.count == 3 })
    }

    @Test func keepsTwelveHalfMovesAroundASlipAndSixElsewhere() async throws {
        let figures = try await run(FakeEngine(scholar), moves: mate).finish()
        // The slip is the sixth half-move, between positions 5 and 6.
        #expect(figures.lines[0].count == 6)
        #expect(figures.lines[5].count == 3) // the table's line is shorter
        #expect(figures.lines.prefix(5).allSatisfy { $0.count <= 6 })
    }

    @Test func buildsAPuzzleFromAMissedSave() async throws {
        let figures = try await run(FakeEngine(scholar)).finish()
        let puzzle = try #require(figures.puzzles?.first)
        #expect(puzzle.at == 6 && puzzle.side == .black && !puzzle.win)
        // g6, the answer Qf3, and Nf6, which still stands twenty points above the next.
        #expect(Array(puzzle.moves.prefix(3)) == [move("g7g6"), move("h5f3"), move("g8f6")])
    }

    @Test func handsOverTheFiguresInTheirOrderHoweverTheSearchesFinish() async throws {
        let reports = Reports()
        let engine = FakeEngine(scholar, uneven: true)
        let figures = try await run(engine).finish { await reports.add($0) }
        let all = await reports.all
        #expect(all.count >= 8)
        for (earlier, later) in zip(all, all.dropFirst()) {
            #expect(later.scores.count >= earlier.scores.count && later.found.count >= earlier.found.count)
            #expect(Array(later.scores.prefix(earlier.scores.count)) == earlier.scores)
        }
        // Each position adds one score, one line and one figure of Maia's.
        #expect(all.allSatisfy { $0.lines.count == $0.scores.count && $0.found.count == min($0.scores.count, mate.count) })
        #expect(all.last == figures)
    }

    @Test func runsNoMoreSearchesAtOnceThanAskedFor() async throws {
        let engine = FakeEngine(uneven: true)
        _ = try await run(engine, width: 3).finish()
        #expect(await engine.mostAtOnce == 3)
    }

    @Test(arguments: [1, 2, 4, 7, 9, 10, 11]) func goesOnAfterAStopToTheSameResult(stopAfter: Int) async throws {
        let whole = try await run(FakeEngine(scholar)).finish()

        let reports = Reports()
        let stopped = Task {
            try await run(FakeEngine(scholar, uneven: true)).finish { figures in
                await reports.add(figures)
                if await reports.all.count == stopAfter { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        let outcome = await stopped.result
        let kept = try #require(await reports.all.last)
        if case .success(let figures) = outcome { #expect(figures == whole) }

        let engine = FakeEngine(scholar)
        let finished = try await run(engine).finish(kept)
        #expect(finished == whole)
        // Nothing that was done is searched again.
        let done = Set((0..<kept.scores.count).map { key(mate.prefix($0).reduce(Position.start) { $0.applying($1) }) })
        let again = await engine.searches.filter { $0.nodes == 300_000 && done.contains($0.position) }
        #expect(again.isEmpty)
    }

    @Test func aFinishedReviewAsksNothing() async throws {
        let whole = try await run(FakeEngine(scholar)).finish()
        let engine = FakeEngine(scholar)
        #expect(try await run(engine).finish(whole) == whole)
        #expect(await engine.searches.isEmpty)
    }

    @Test func scoresTheEndOfAGameThatTheRulesDidNotEnd() async throws {
        let figures = try await run(FakeEngine(), moves: Array(mate.prefix(4))).finish()
        #expect(figures.scores.count == 5 && figures.scores[4] != nil)
    }

    @Test func givesNoScoreToAThirdRepetitionButSearchesOnPastOne() async throws {
        let shuffle = moves("g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8")
        let ended = try await run(FakeEngine(), moves: shuffle).finish()
        #expect(ended.scores.count == 9 && ended.scores[8] == nil)
        // An imported game may play on: every position a move was made from is searched.
        let longer = try await run(FakeEngine(), moves: shuffle + [move("e2e4")]).finish()
        #expect(longer.scores[8] != nil && longer.scores.count == 10)
    }

    @Test func roundsMaiasChancesToThousandths() async throws {
        let figures = try await run(FakeEngine(), moves: Array(mate.prefix(2)), players: FakePlayers(chance: 0.0625)).finish()
        #expect(figures.found == [[63, 63], [63, 63]])
    }

    @Test func givesTheGraphWhitesChanceAfterEveryMoveDone() async throws {
        let figures = try await run(FakeEngine(scholar)).finish()
        let positions = mate.reduce(into: [Position.start]) { $0.append($0.last!.applying($1)) }
        let chances = figures.chances(in: positions)
        // The last position is mate, which has no score.
        #expect(chances.count == 8 && chances[6] == 100 && chances[7] == 100)
        #expect(chances[0] > 50 && chances[0] < 55)
        #expect(ReviewFigures().chances(in: positions) == [])
    }

    @Test func turnsAnEnginesScoreToWhitesSide() {
        #expect(Score(centipawns: 35, for: .white) == .centipawns(35))
        #expect(Score(centipawns: 35, for: .black) == .centipawns(-35))
        // An engine counts half-moves to mate; a review stores moves.
        #expect(Score(mateInHalfMoves: 5, for: .white) == .mate(3))
        #expect(Score(mateInHalfMoves: 1, for: .black) == .mate(-1))
        #expect(Score(mateInHalfMoves: -4, for: .white) == .mate(-2))
        #expect(Score(mateInHalfMoves: -2, for: .black) == .mate(1))
    }
}
