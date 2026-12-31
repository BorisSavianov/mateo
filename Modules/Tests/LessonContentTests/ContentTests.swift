import ChessCore
import Engines
import Foundation
import Lessons
import Testing

@testable import Review

/// Every position of every lesson. The checks that need the engine run with LESSONS_CHECK=1.
@Suite struct ContentTests {
    static let checks = ProcessInfo.processInfo.environment["LESSONS_CHECK"] != nil
    private static let engine = Result {
        let network = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Vendor/downloads/\(Stockfish.networkName)")
        return try Stockfish(network: network, searches: 4)
    }

    @Test func thereAreTwelveWithNamesOfTheirOwn() {
        #expect(Course.lessons.count == 12)
        #expect(Set(Course.lessons.map(\.id)).count == Course.lessons.count && Set(Course.lessons.map(\.title)).count == Course.lessons.count)
    }

    @Test(arguments: Course.lessons) func theShapeOfALesson(_ lesson: Lesson) throws {
        let sentences = lesson.idea.joined(separator: " ").components(separatedBy: ". ").count
        #expect((3...4).contains(sentences), "\(lesson.id) has \(sentences) sentences")
        #expect((3...5).contains(lesson.positions.count), "\(lesson.id)")
        for position in lesson.positions {
            let board = try Position(fen: position.fen)
            let facts = Set(Fact.all(in: board).map(\.kind.rawValue))
            #expect(position.shows.allSatisfy(facts.contains), "\(lesson.id) \(position.fen) shows \(facts.sorted())")
            guard case .find(let answers, _) = position.task else { continue }
            let legal = Set(board.legalMoves().map(\.uci))
            #expect(!answers.isEmpty && answers.allSatisfy(legal.contains), "\(lesson.id) \(position.fen) \(answers)")
        }
    }

    private func position(_ id: String, _ index: Int) throws -> (Position, [String]) {
        let lesson = try #require(Course.lessons.first { $0.id == id })
        guard case .find(let answers, _) = lesson.positions[index].task else { throw CancellationError() }
        return (try Position(fen: lesson.positions[index].fen), answers)
    }

    @Test func theTradeAskedForIsATrade() throws {
        let (board, answers) = try position("trades", 0)
        let take = try #require(Move(uci: answers[0]))
        #expect(board.applying(take).legalMoves().contains { $0.to == take.to }, "the queen is taken back")
    }

    @Test(arguments: [("idle-piece", 0, "c1g5"), ("pawn-breaks", 1, "c7c5"), ("space", 1, "d4b3"), ("space", 3, "c6d4")])
    func aMoveThatDoesWhatIsAskedIsAccepted(id: String, index: Int, move: String) throws {
        #expect(try position(id, index).1.contains(move))
    }

    private static func best(_ position: Position, nodes: Int) async throws -> ScoredLine {
        let line = try await engine.get().search(position, nodes: nodes, lines: 1, priority: .background).lines[0]
        let side = position.sideToMove
        let score: Score = switch line.score {
        case .centipawns(let value): Score(centipawns: value, for: side)
        case .mate(let plies): Score(mateInHalfMoves: plies, for: side)
        }
        return ScoredLine(score: score, moves: line.moves)
    }

    @Test(.enabled(if: checks), arguments: Course.lessons) func everyAnswerIsAsGoodAsAny(_ lesson: Lesson) async throws {
        for position in lesson.positions {
            guard case .find(let answers, _) = position.task else { continue }
            let board = try Position(fen: position.fen), side = board.sideToMove
            let best = try await Self.best(board, nodes: 3_000_000)
            for answer in answers {
                let move = try #require(Move(uci: answer))
                if move == best.moves.first { continue }
                let after = board.applying(move)
                let chance = after.legalMoves().isEmpty ? GameReview.chanceOfAFinishedGame(after)
                    : try await Self.best(after, nodes: 3_000_000).score.winningChance(for: .white)
                let loss = best.score.winningChance(for: side) - (side == .white ? chance : 100 - chance)
                #expect(loss < 5, "\(lesson.id) \(position.fen): \(answer) loses \(Int(loss)) against \(best.moves.first?.uci ?? "?")")
            }
        }
    }

    @Test(.enabled(if: checks), arguments: Course.lessons) func everyPlayedOutPositionCanBeReached(_ lesson: Lesson) async throws {
        for position in lesson.positions {
            guard case .playOut(let goal) = position.task else { continue }
            let start = try Position(fen: position.fen), side = start.sideToMove
            var game = Game(start: start), playOut = PlayOut(goal: goal, side: side), verdict = PlayOut.Verdict.goOn
            while verdict == .goOn && game.moves.count < 120 {
                let line = game.outcome == nil ? try await Self.best(game.position, nodes: 1_000_000) : nil
                if !game.moves.isEmpty { verdict = playOut.judge(game, chance: line?.score.winningChance(for: side) ?? 50) }
                if verdict == .goOn, let move = line?.moves.first { try game.play(move) }
            }
            #expect(verdict == .reached, "\(lesson.id) \(position.fen): \(verdict) after \(game.moves.map(\.uci).joined(separator: " "))")
        }
    }
}
