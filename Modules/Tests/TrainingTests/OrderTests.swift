import Testing
@testable import Training

/// Devices get each other's attempts in any order. Nothing worked out from them may depend on it.
@Suite struct OrderTests {
    @Test func theSameAttemptsInAnyOrderGiveTheSameResults() throws {
        var source = Collection()
        source.add(30, rated: 1100)
        var random = Seeded(4)
        let puzzles = (0..<30).map { "1100-\($0)" } + ["game:3", "game:8", "game:20"]
        // Few puzzles and few moments, so that puzzles repeat and two devices share milliseconds.
        var attempts = (0..<80).map { _ in
            let moment = Int.random(in: 0..<40, using: &random) * day / 2
            return attempt(
                puzzles.randomElement(using: &random)!, at: moment, solved: .random(using: &random),
                rating: Int.random(in: 900...1300, using: &random),
                kind: Attempt.Kind.allCases.randomElement(using: &random)!,
                device: ["aaaaaaaa", "bbbbbbbb"].randomElement(using: &random)!
            )
        }
        // Even two attempts with the very same stamp, which the app never writes, have one order.
        attempts.append(attempt("1100-0", at: -day, solved: true))
        attempts.append(attempt("1100-0", at: -day, solved: false))
        var starts = [
            ChosenStart(rating: 1000, stamp: Stamp(5, "aaaaaaaa")), ChosenStart(rating: 1400, stamp: Stamp(5, "bbbbbbbb")),
            ChosenStart(rating: 1700, stamp: Stamp(5, "aaaaaaaa")),
        ]
        let own = ["game:3", "game:8", "game:20", "game:44"]
        let today = LocalDay("1970-01-20")!

        let history = RatingHistory(attempts: attempts, starts: starts)
        let due = try MissedPuzzles.due(on: today, attempts: attempts, own: own, from: source)
        #expect(history.points.count > 10 && due.count > 5)

        for _ in 0..<1000 {
            attempts.shuffle(using: &random)
            starts.shuffle(using: &random)
            #expect(RatingHistory(attempts: attempts, starts: starts) == history)
            #expect(try MissedPuzzles.due(on: today, attempts: attempts, own: own, from: source) == due)
        }
    }
}
