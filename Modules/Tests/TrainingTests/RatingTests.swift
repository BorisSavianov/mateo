import Testing
@testable import Training

@Suite struct RatingTests {
    private func close(_ a: Double, _ b: Double, within: Double = 1e-9) -> Bool { abs(a - b) <= within }

    /// The example in Glickman's "The Glicko system": 1500 with deviation 200 plays three games in one
    /// period and ends at 1464 and 151.4. The app's periods hold one game each, so this runs the same
    /// formula with all three at once. Neither the floor of 75 nor the limits of the rating come into it.
    @Test func matchesThePapersExample() {
        let after = PuzzleRating(rating: 1500, deviation: 200).playing([
            .init(rating: 1400, deviation: 30, score: 1),
            .init(rating: 1550, deviation: 100, score: 0),
            .init(rating: 1700, deviation: 300, score: 0),
        ])
        #expect(close(after.rating, 1464, within: 0.5))
        #expect(close(after.deviation, 151.4, within: 0.05))
    }

    /// The table in the architecture: what a puzzle at your level moves the rating by. The table gives no
    /// puzzle deviation; its figures come out with 80.
    @Test func movesAsTheArchitectureSays() {
        func gain(deviation: Double) -> Double {
            PuzzleRating(rating: 1200, deviation: deviation).playing([.init(rating: 1200, deviation: 80, score: 1)]).rating - 1200
        }
        #expect(gain(deviation: 350).rounded() == 175)
        #expect(gain(deviation: 75).rounded() == 15)
        #expect(gain(deviation: PuzzleRating(rating: 1200, deviation: 75).rested(days: 365).deviation).rounded() == 53)
    }

    /// The expected figures come from a separate program written from the paper (Python), not from this code.
    @Test func replayMatchesAnIndependentCalculation() {
        let history = RatingHistory(
            attempts: [
                attempt("a", at: 0, rating: 900, deviation: 80),
                attempt("b", at: 60_000, solved: false, rating: 850, deviation: 75),
                attempt("c", at: 10 * day + day / 2, rating: 1000, deviation: 90),
                attempt("d", at: 400 * day, solved: false, rating: 1100, deviation: 77),
                attempt("e", at: 2600 * day, rating: 1200, deviation: 76),
            ],
            starts: [ChosenStart(rating: 1000, stamp: Stamp(0, "k7q2m4xa"))]
        )
        let expected: [(before: Double, rating: Double, deviation: Double)] = [
            (350.0, 1132.1416929540198, 255.07043138212833),
            (255.07049427324668, 897.7559755657103, 224.66767306511684),
            (225.74461507898897, 1029.979523646804, 193.52700162736963),
            (235.47314148089146, 941.738436052936, 197.79583470418618),
            (350.0, 1290.1757689310775, 277.3827234588655),
        ]
        #expect(history.points.count == expected.count)
        for (point, figures) in zip(history.points, expected) {
            #expect(close(point.before.deviation, figures.before))
            #expect(close(point.after.rating, figures.rating))
            #expect(close(point.after.deviation, figures.deviation))
        }
        #expect(history.current == history.points.last?.after)
    }

    @Test func startsAt1200WithoutAChoice() {
        let history = RatingHistory(attempts: [], starts: [])
        #expect(history.current == PuzzleRating(rating: 1200, deviation: 350))
    }

    @Test func onlyTheEarliestStartCounts() {
        let early = ChosenStart(rating: 900, stamp: Stamp(5, "bbbbbbbb"))
        let late = ChosenStart(rating: 1600, stamp: Stamp(9, "aaaaaaaa"))
        #expect(RatingHistory(attempts: [], starts: [late, early]).current.rating == 900)
        // The same millisecond on two devices: the device ID decides.
        let other = ChosenStart(rating: 1600, stamp: Stamp(5, "cccccccc"))
        #expect(RatingHistory(attempts: [], starts: [other, early]).current.rating == 900)
    }

    @Test func theRatingStaysBetween400And3000() {
        func rating(start: Int, solved: Bool) -> Double {
            RatingHistory(
                attempts: [attempt("a", at: 1, solved: solved, rating: start)],
                starts: [ChosenStart(rating: start, stamp: Stamp(0, "k7q2m4xa"))]
            ).current.rating
        }
        #expect(rating(start: 420, solved: false) == 400)
        #expect(rating(start: 2990, solved: true) == 3000)
        #expect(RatingHistory(attempts: [], starts: [ChosenStart(rating: 100, stamp: Stamp(0, "a"))]).current.rating == 400)
        #expect(RatingHistory(attempts: [], starts: [ChosenStart(rating: 5000, stamp: Stamp(0, "a"))]).current.rating == 3000)
    }

    @Test func theDeviationStaysBetween75And350() {
        let many = (0..<200).map { attempt("p\($0)", at: $0 * 1000, solved: $0.isMultiple(of: 2), rating: 1200) }
        #expect(RatingHistory(attempts: many, starts: []).current.deviation == 75)
        #expect(PuzzleRating(rating: 1200, deviation: 200).rested(days: 100_000).deviation == 350)
        #expect(PuzzleRating(rating: 1200, deviation: 200).rested(days: 0).deviation == 200)
    }

    @Test(arguments: [Attempt.Kind.session, .daily])
    func theFirstAttemptInASessionOrAsTheDailyIsRated(kind: Attempt.Kind) {
        #expect(RatingHistory(attempts: [attempt("a", at: 1, kind: kind)], starts: []).points.count == 1)
    }

    @Test(arguments: [Attempt.Kind.again, .own])
    func returnedAndOwnPuzzlesAreNeverRated(kind: Attempt.Kind) {
        #expect(RatingHistory(attempts: [attempt("a", at: 1, kind: kind)], starts: []).points.isEmpty)
    }

    @Test func eachPuzzleCountsOnceAndByStamp() {
        let first = attempt("a", at: 1, solved: false)
        let again = attempt("a", at: 2, solved: true)
        let history = RatingHistory(attempts: [again, first], starts: [])
        #expect(history.points.map(\.attempt) == [first])
    }

    /// "The first attempt at a puzzle" means any attempt: if that one isn't rated, no later one is.
    @Test func aPuzzleFirstTriedUnratedStaysUnrated() {
        let history = RatingHistory(attempts: [attempt("a", at: 1, kind: .again), attempt("a", at: 2)], starts: [])
        #expect(history.points.isEmpty)
    }

    @Test func anAttemptWithoutThePuzzlesRatingIsNotRated() {
        let history = RatingHistory(attempts: [attempt("a", at: 1, rating: nil, deviation: nil)], starts: [])
        #expect(history.points.isEmpty)
    }

    /// A break is counted from the last rated attempt, not from an unrated one in between.
    @Test func unratedAttemptsDoNotShortenABreak() {
        let rated = [attempt("a", at: 0), attempt("c", at: 100 * day)]
        let between = attempt("b", at: 99 * day, kind: .again)
        #expect(RatingHistory(attempts: rated + [between], starts: []) == RatingHistory(attempts: rated, starts: []))
    }

    @Test func theChoiceOfStartIsAskedForOnce() {
        let start = ChosenStart(rating: 900, stamp: Stamp(1, "a"))
        #expect(ChosenStart.isNeeded(starts: [], attempts: []))
        #expect(!ChosenStart.isNeeded(starts: [start], attempts: []))
        #expect(!ChosenStart.isNeeded(starts: [], attempts: [attempt("a", at: 1, kind: .own)]))
    }
}
