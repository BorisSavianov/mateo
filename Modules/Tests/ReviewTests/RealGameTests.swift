import ChessCore
import Foundation
import Testing

@testable import Review

/// GitHub's shared machine is slower than any Mac the limits were set for, so they're checked on real ones.
let isSharedMachine = ProcessInfo.processInfo.environment["CI"] != nil

/// The 120 real games of Phase 5, held against the separate program (Scripts/make-review-fixtures.py).
@Suite struct RealGameTests {
    struct RealGame: Decodable {
        let moves, scores, best: String
        let found: [Int]
        /// The second pass, by half-move: "score move" for each line. It exists only where Phase 8 searched.
        let deep: [String: [String]]
        /// One letter a move: with every candidate confirmed, with no second pass, and with Phase 8's.
        let every, none, real: String
        let accuracy: [Double]?
        let moments: [Int]
        let puzzles: [String]
    }

    static let games = try! JSONDecoder().decode([RealGame].self, from: Data(realGamesJSON.utf8))

    static func score(_ text: Substring) -> Score {
        text.hasPrefix("#") ? .mate(Int(text.dropFirst())!) : .centipawns(Int(text)!)
    }

    static func input(_ game: RealGame) -> ReviewInput {
        let scores = game.scores.split(separator: " ").map { entry -> PositionScore? in
            if entry == "-" { return nil }
            let pair = entry.split(separator: ",")
            return PositionScore(best: score(pair[0]), second: pair.count > 1 ? score(pair[1]) : nil)
        }
        let lines = game.best.split(separator: " ").map { $0 == "-" ? [] : [move(String($0))] }
        let deep = game.deep.map { halfMove, lines in
            (Int(halfMove)!, lines.map { line in
                let parts = line.split(separator: " ")
                return ScoredLine(score: score(parts[0]), moves: [move(String(parts[1]))])
            })
        }
        return ReviewInput(start: .start, moves: moves(game.moves), scores: scores, lines: lines, found: game.found,
                           secondPass: Dictionary(uniqueKeysWithValues: deep))
    }

    /// A second pass that agrees with whatever the first one found.
    static func agreeing(_ input: ReviewInput) -> ReviewInput {
        var confirmed = input
        var position = input.start
        for (index, played) in input.moves.enumerated() {
            let white = position.sideToMove == .white
            let other = position.legalMoves().first { $0 != played }
            confirmed.secondPass[index + 1] = [ScoredLine(score: .centipawns(white ? 110 : -110), moves: [played])]
                + (other.map { [ScoredLine(score: .centipawns(white ? -110 : 110), moves: [$0])] } ?? [])
            position = position.applying(played)
        }
        return confirmed
    }

    static func letters(_ review: GameReview) -> String {
        String(review.moves.map { move in
            switch move.label {
            case .missedWin: "w"
            case .blunder: "b"
            case .mistake: "m"
            case .inaccuracy: "i"
            case .opening: "o"
            case .brilliant: "r"
            case .strong: "s"
            case .best: "t"
            case nil: "-"
            }
        })
    }

    @Test func allGamesAreThere() {
        #expect(Self.games.count == 120)
        #expect(Self.games.map(\.found.count).reduce(0, +) == 8326)
    }

    @Test func labelsMatchWithEveryCandidateConfirmed() throws {
        for (number, game) in Self.games.enumerated() {
            let review = try GameReview(Self.agreeing(Self.input(game)))
            #expect(Self.letters(review) == game.every, "game \(number)")
        }
    }

    @Test func labelsMatchWithoutASecondPass() throws {
        for (number, game) in Self.games.enumerated() {
            var input = Self.input(game)
            input.secondPass = [:]
            #expect(Self.letters(try GameReview(input)) == game.none, "game \(number)")
        }
    }

    @Test func labelsAccuracyMomentsAndPuzzlesMatch() throws {
        for (number, game) in Self.games.enumerated() {
            let review = try GameReview(Self.input(game))
            #expect(Self.letters(review) == game.real, "game \(number)")
            #expect(review.keyMoments == game.moments, "game \(number)")
            let puzzles = review.puzzles.map { "\($0.at) \($0.win ? "win" : "save") \($0.moves[0].uci)" }
            #expect(puzzles == game.puzzles, "game \(number)")
            #expect((review.accuracy == nil) == (game.accuracy == nil), "game \(number)")
            if let mine = review.accuracy, let theirs = game.accuracy {
                #expect(abs(mine.white - theirs[0]) < 0.00001 && abs(mine.black - theirs[1]) < 0.00001,
                        "game \(number): \(mine) against \(theirs)")
            }
        }
    }

    @Test func theSameInputGivesTheSameReviewQuickly() throws {
        // This thread's own time, so that the tests running beside this one don't count against it.
        func now() -> Duration { .nanoseconds(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) }
        var times: [(time: Duration, game: Int)] = []
        for (number, game) in Self.games.enumerated() {
            let input = Self.input(game)
            let started = now()
            let first = try GameReview(input)
            times.append((now() - started, number))
            #expect(try GameReview(input) == first)
        }
        times.sort { $0.time > $1.time }
        let total = times.reduce(Duration.zero) { $0 + $1.time }
        print("Review of a whole game: \(total / times.count) on average; slowest \(times.prefix(3))")
        #expect(isSharedMachine || times[0].time < .milliseconds(50))
    }
}
