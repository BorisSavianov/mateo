import Foundation
import Testing
@testable import Training

@Suite struct NextTenTests {
    /// Ten puzzles at every rating from 0 to 3200.
    private static let wide: Collection = {
        var collection = Collection()
        for rating in 0...3200 { collection.add(10, rated: rating) }
        return collection
    }()

    private func ten(
        _ source: Collection, rating: Double = 1200, tried: Set<String> = [], after previous: String? = nil, seed: UInt64 = 1
    ) throws -> [String] {
        var generator = Seeded(seed)
        return try PuzzleChoice.nextTen(rating: rating, tried: tried, after: previous, from: source, using: &generator)
    }

    private func drawn(_ source: Collection, rating: Double = 1200, tried: Set<String> = []) throws -> Set<Int> {
        var ratings: Set<Int> = []
        for seed in 0..<300 {
            for id in try ten(source, rating: rating, tried: tried, seed: UInt64(seed)) { ratings.insert(source.ratings[id]!) }
        }
        return ratings
    }

    @Test func drawsTenDifferentPuzzlesBelowYourRating() throws {
        let puzzles = try ten(Self.wide)
        #expect(Set(puzzles).count == 10)
        let ratings = try drawn(Self.wide)
        #expect(ratings.min() == 950)
        #expect(ratings.max() == 1150)
    }

    @Test func theRangeFollowsTheRatingAsShown() throws {
        let ratings = try drawn(Self.wide, rating: 1199.6)
        #expect(ratings.min() == 950 && ratings.max() == 1150)
    }

    @Test func theSameDrawsGiveTheSamePuzzles() throws {
        #expect(try ten(Self.wide, seed: 7) == ten(Self.wide, seed: 7))
        #expect(try ten(Self.wide, seed: 7) != ten(Self.wide, seed: 8))
    }

    @Test func leavesOutTriedAndDailyPuzzles() throws {
        var source = Collection()
        source.add(80, rated: 1100)
        source.dailyList = (0..<10).map { "1100-\($0)" }
        let tried = Set((10..<20).map { "1100-\($0)" })
        var seen: Set<String> = []
        for seed in 0..<200 { seen.formUnion(try ten(source, tried: tried, seed: UInt64(seed))) }
        #expect(seen == Set((20..<80).map { "1100-\($0)" }))
    }

    /// Widening by 50 at both ends stops as soon as 50 are left, and no sooner.
    @Test func widensTheRangeUntilFiftyAreLeft() throws {
        var source = Collection()
        source.add(29, rated: 1000)
        source.add(10, rated: 900)  // the first step: 900 to 1200
        source.add(10, rated: 1200)
        source.add(30, rated: 850)  // the second: 850 to 1250
        source.add(30, rated: 800)  // never needed
        source.add(30, rated: 1251)
        #expect(try drawn(source) == [1000, 900, 1200, 850])
        source.add(1, rated: 1150)
        #expect(try drawn(source) == [1000, 1150, 900, 1200])
        // Fifty in the range itself: nothing is added.
        source.add(20, rated: 1100)
        #expect(try drawn(source) == [1000, 1150, 1100])
    }

    @Test func triedPuzzlesCountTowardsNeitherTheFiftyNorTheDraw() throws {
        var source = Collection()
        source.add(60, rated: 1000)
        source.add(60, rated: 900)
        #expect(try drawn(source) == [1000])
        #expect(try drawn(source, tried: Set((0..<11).map { "1000-\($0)" })) == [1000, 900])
    }

    @Test func givesWhatIsLeftWhenTheCollectionRunsOut() throws {
        var source = Collection()
        source.add(4, rated: 100)
        source.add(3, rated: 3200)
        #expect(Set(try ten(source)).count == 7)
        #expect(try ten(Collection()).isEmpty)
    }

    @Test func noTwoInARowShareAPattern() throws {
        var source = Collection()
        source.add(40, rated: 1000, patterns: ["fork"])
        source.add(30, rated: 1001, patterns: ["pin"])
        source.add(5, rated: 1002, patterns: ["fork", "pin"])
        source.add(10, rated: 1003)
        for seed in 0..<500 {
            let puzzles = try ten(source, seed: UInt64(seed))
            #expect(puzzles.count == 10)
            for (a, b) in zip(puzzles, puzzles.dropFirst()) {
                #expect(source.patterns(of: a).isDisjoint(with: source.patterns(of: b)), "\(a) then \(b)")
            }
        }
    }

    @Test func theFirstOfTheNextTenDiffersFromTheOneBefore() throws {
        var source = Collection()
        source.add(40, rated: 1000, patterns: ["fork"])
        source.add(40, rated: 1001, patterns: ["pin"])
        for seed in 0..<100 {
            let first = try #require(try ten(source, after: "1000-0", seed: UInt64(seed)).first)
            #expect(source.patterns(of: first) == ["pin"])
        }
    }

    /// If every puzzle left shares the pattern, you still get your ten.
    @Test func givesTenEvenWhenThePatternCannotChange() throws {
        var source = Collection()
        source.add(60, rated: 1000, patterns: ["fork"])
        #expect(Set(try ten(source)).count == 10)
    }
}

@Suite struct DailyPuzzleTests {
    private func number(_ day: String) -> Int { PuzzleChoice.dailyNumber(on: LocalDay(day)!) }

    @Test func countsDaysFrom2027() {
        #expect(number("2027-01-01") == 0)
        #expect(number("2027-01-02") == 1)
        #expect(number("2027-12-31") == 364)
        #expect(number("2028-01-01") == 365)
    }

    @Test func goesRoundAfter2000DaysAndIsNeverNegative() {
        let start = LocalDay("2027-01-01")!
        #expect(PuzzleChoice.dailyNumber(on: start.adding(1999)) == 1999)
        #expect(PuzzleChoice.dailyNumber(on: start.adding(2000)) == 0)
        #expect(number("2026-12-31") == 1999)
        #expect(number("2026-12-26") == 1994)
        for offset in stride(from: -9000, through: 9000, by: 7) {
            #expect((0..<2000).contains(PuzzleChoice.dailyNumber(on: start.adding(offset))))
        }
    }

    @Test func isTheSameOnBothDevicesOnTheSameDate() throws {
        var source = Collection()
        source.add(2000, rated: 1200)
        source.dailyList = (0..<2000).map { "1200-\($0)" }
        #expect(try PuzzleChoice.daily(on: LocalDay("2027-01-03")!, from: source) == "1200-2")
        // The same moment is a different date, and so a different puzzle, on either side of the date line.
        let moment = try Date("2027-01-03T11:30:00Z", strategy: .iso8601)
        let east = LocalDay(moment, in: TimeZone(identifier: "Pacific/Kiritimati")!)
        #expect(try PuzzleChoice.daily(on: east, from: source) == "1200-3")
    }

    @Test func isNothingWithoutAList() throws {
        #expect(try PuzzleChoice.daily(on: LocalDay("2027-01-03")!, from: Collection()) == nil)
    }
}
