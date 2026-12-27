import Testing
@testable import Training

/// A counted game as a test needs it.
func game(_ id: String, at milliseconds: Int, against opponent: Double = 1000, score: Double = 1) -> CountedGame {
    CountedGame(id: id, opponent: opponent, score: score, ended: milliseconds)
}

/// `count` games against 1000, an hour apart, won and lost in turn.
func evenGames(_ count: Int) -> [CountedGame] {
    (0..<count).map { game("g\($0)", at: 1_800_000_000_000 + $0 * 3_600_000, score: $0.isMultiple(of: 2) ? 1 : 0) }
}

@Suite struct StrengthEstimateTests {
    private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= 1e-9 }
    private func entered(_ rating: Int?, at time: Int = 5, on device: String = "a") -> EnteredRating {
        EnteredRating(rating: rating, stamp: Stamp(time, device))
    }

    /// The expected figures come from a separate program written from the data reference (Python).
    @Test func replaysTheGamesByThePuzzleRatingsRule() {
        let start = 1_800_000_000_000
        let games = [
            game("a", at: start, against: 1000.375, score: 1),
            game("b", at: start + day / 2, against: 1200, score: 0),
            game("c", at: start + 3 * day, against: 1100, score: 0.5),
            game("d", at: start + 40 * day + day / 4, against: 975, score: 1),
        ]
        let expected = [(1175.0356280086155, 252.46239967593542), (1064.7518965424026, 207.72705903995544),
                        (1073.4030957056684, 180.8669209403011), (1129.4523774472966, 166.56376501381618)]
        for (count, figures) in expected.enumerated() {
            let estimate = StrengthEstimate(games: Array(games.prefix(count + 1)), entered: []).onAppsScale
            #expect(close(estimate.rating, figures.0) && close(estimate.deviation, figures.1))
        }
    }

    @Test func startsAt1000AndKnowsNothing() {
        let estimate = StrengthEstimate(games: [], entered: [])
        #expect(estimate.onAppsScale == PuzzleRating(rating: 1000, deviation: 350))
        #expect(estimate.range == nil && estimate.missingGames == 10)
    }

    @Test func theOrderOfArrivalDoesNotMatter() {
        // Two games that ended in the same millisecond, on two devices: their IDs decide.
        let games = [game("a", at: 5, against: 800), game("b", at: 5, against: 1300, score: 0), game("c", at: 9)]
        let estimate = StrengthEstimate(games: games, entered: [])
        #expect(StrengthEstimate(games: games.reversed(), entered: []) == estimate)
        #expect(StrengthEstimate(games: [games[1], games[2], games[0]], entered: []) == estimate)
    }

    // MARK: What is shown

    @Test func saysHowManyGamesAreMissing() {
        let nine = StrengthEstimate(games: evenGames(9), entered: [])
        #expect(nine.missingGames == 1 && nine.range == nil && nine.rating == nil)
        let ten = StrengthEstimate(games: evenGames(10), entered: [])
        #expect(ten.missingGames == 0 && ten.range != nil)
        #expect(StrengthEstimate(games: evenGames(11), entered: []).missingGames == 0)
    }

    /// Ten even games against 1000 give 997 ± 111 by the separate program.
    @Test func theRangeEndsAtRoundFigures() {
        let estimate = StrengthEstimate(games: evenGames(10), entered: [])
        #expect(estimate.range == 890...1110)
        #expect(estimate.rating == 997)
    }

    // MARK: Your rating on Chess.com

    @Test func theEnteredRatingMovesTheScalePartOfTheWay() {
        let estimate = StrengthEstimate(games: evenGames(10), entered: [entered(1300)])
        #expect(close(estimate.shift, 168.26733591727157))
        #expect(estimate.rating == 1166 && estimate.range == 1050...1280)
        #expect(close(estimate.onAppsScale.rating, 997.4505734117987))
    }

    @Test func nothingMovesBeforeTenGames() {
        #expect(StrengthEstimate(games: evenGames(9), entered: [entered(1300)]).shift == 0)
    }

    @Test func theLatestEntryCountsAndCanBeCleared() {
        let games = evenGames(10), one = StrengthEstimate(games: games, entered: [entered(1300)]).shift
        #expect(StrengthEstimate(games: games, entered: [entered(1300, at: 9), entered(700, at: 3)]).shift == one)
        #expect(StrengthEstimate(games: games, entered: [entered(1300, at: 9, on: "b"), entered(700, at: 9, on: "a")]).shift == one)
        #expect(StrengthEstimate(games: games, entered: [entered(1300, at: 3), entered(nil, at: 9)]).shift == 0)
    }

    /// Such an entry can only come from damage or a mistake elsewhere. The one before it still counts.
    @Test(arguments: [0, -5, 99, 3501, Int.max]) func anImpossibleEntryIsPassedOver(rating: Int) {
        let games = evenGames(10)
        #expect(StrengthEstimate(games: games, entered: [entered(rating)]).shift == 0)
        #expect(StrengthEstimate(games: games, entered: [entered(1300, at: 3), entered(rating, at: 9)]).shift > 0)
    }

    // MARK: The suggested opponent

    @Test func suggestsTheOfferedRatingNearestToYours() {
        let offered = Array(stride(from: 600, through: 2050, by: 50))
        func suggestion(_ games: [CountedGame], _ entries: [EnteredRating] = []) -> Int? {
            StrengthEstimate(games: games, entered: entries).suggestedOpponent(among: offered)
        }
        #expect(suggestion(evenGames(9)) == nil)
        #expect(suggestion(evenGames(10)) == 1000)
        #expect(suggestion(evenGames(10), [entered(1300)]) == 1150)
        // Never beyond what's offered.
        #expect(suggestion((0..<40).map { game("g\($0)", at: $0 + 1, against: 600, score: 0) }) == 600)
        #expect(suggestion((0..<60).map { game("g\($0)", at: $0 + 1, against: 2050) }) == 2050)
        #expect(StrengthEstimate(games: evenGames(10), entered: []).suggestedOpponent(among: []) == nil)
    }

    // MARK: Damaged records

    /// A game without its time comes first, and no break is counted from it.
    @Test func aGameWithoutATimeCausesNoBreak() {
        let games = evenGames(10), timeless = game("x", at: 0)
        let estimate = StrengthEstimate(games: games + [timeless], entered: [])
        #expect(estimate.games == 11)
        #expect(estimate.onAppsScale.deviation < StrengthEstimate(games: games, entered: []).onAppsScale.deviation)
    }

    @Test func impossibleTimesAndFiguresDoNoHarm() {
        let odd = [game("a", at: .min), game("b", at: .max), game("c", at: 5, against: .nan), game("d", at: 6, against: .infinity),
                   game("e", at: 7, score: 17), game("f", at: 8, score: .nan)]
        let estimate = StrengthEstimate(games: evenGames(10) + odd, entered: [])
        // The two with strange times count. The four without a usable opponent or score don't.
        #expect(estimate.games == 12)
        #expect((400...3000).contains(estimate.onAppsScale.rating) && (75...350).contains(estimate.onAppsScale.deviation))
    }
}
