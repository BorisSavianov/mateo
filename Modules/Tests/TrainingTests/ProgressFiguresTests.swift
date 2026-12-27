import Foundation
import Testing
@testable import Training

@Suite struct ProgressFiguresTests {
    private func figures(_ attempts: [Attempt], starts: [ChosenStart] = [], patterns: [String: Set<String>] = [:],
                         games: [CountedGame] = []) -> ProgressFigures {
        ProgressFigures(attempts: attempts, starts: starts, patterns: patterns, games: games, entered: [])
    }

    @Test func nothingYet() {
        let empty = figures([], starts: [ChosenStart(rating: 900, stamp: Stamp(1, "a"))])
        #expect(empty.puzzleRating == nil && empty.curve.isEmpty && empty.themes.isEmpty && empty.practised.isEmpty)
        #expect(empty.strength.missingGames == 10)
    }

    // MARK: Puzzle rating over time

    /// One point for each day with a rated puzzle: where the rating stood after the day's last one.
    @Test func theCurveHasOnePointADay() {
        let attempts = [attempt("a", at: 1000), attempt("b", at: 2000, solved: false), attempt("c", at: 3 * day),
                        attempt("d", at: 4 * day, kind: .own)]
        let history = RatingHistory(attempts: attempts, starts: []), shown = figures(attempts.reversed())
        #expect(shown.curve.map(\.day.description) == ["1970-01-01", "1970-01-04"])
        #expect(shown.curve.map(\.rating) == [history.points[1].after, history.points[2].after].map { Int($0.rating.rounded()) })
        #expect(shown.puzzleRating == shown.curve.last?.rating)
    }

    /// Flying west, a later puzzle can have an earlier date. The curve still runs from left to right.
    @Test func theDaysAreInOrderWhateverTheTimeZone() {
        let attempts = [attempt("a", at: 1000, on: "2027-01-06"), attempt("b", at: 2000, on: "2027-01-05"), attempt("c", at: 3000, on: "2027-01-06")]
        #expect(figures(attempts).curve.map(\.day.description) == ["2027-01-05", "2027-01-06"])
    }

    // MARK: Results by theme

    private func many(_ name: String, tried: Int, solved: Int, from start: Int, kind: Attempt.Kind = .session) -> [Attempt] {
        (0..<tried).map { attempt("\(name)\($0)", at: start + $0, solved: $0 < solved, kind: kind) }
    }

    @Test func countsTheFirstTryAtEachPuzzleForEveryPatternItHas() {
        let attempts = many("f", tried: 8, solved: 5, from: 1000) + many("p", tried: 6, solved: 3, from: 2000)
            // Neither a returned puzzle nor one from your own games says how well you see a pattern at first sight.
            + many("f", tried: 8, solved: 8, from: 3000, kind: .again) + many("x", tried: 9, solved: 9, from: 4000, kind: .own)
        var patterns: [String: Set<String>] = [:]
        for number in 0..<9 {
            patterns["f\(number)"] = ["fork"]
            patterns["p\(number)"] = ["pin", "fork"]
            patterns["x\(number)"] = ["fork"]
        }
        let themes = figures(attempts, patterns: patterns).themes
        #expect(themes == [ThemeResult(name: "fork", tried: 14, solved: 8), ThemeResult(name: "pin", tried: 6, solved: 3)])
        #expect(themes.map(\.percent) == [57, 50])
    }

    /// One puzzle would show as 0% or 100%.
    @Test func aThemeAppearsAfterFivePuzzles() {
        let attempts = many("a", tried: 5, solved: 4, from: 0) + many("b", tried: 4, solved: 4, from: 100)
        let patterns = Dictionary(uniqueKeysWithValues: attempts.map { ($0.puzzle, Set([$0.puzzle.hasPrefix("a") ? "pin" : "fork"])) })
        #expect(figures(attempts, patterns: patterns).themes.map(\.name) == ["pin"])
    }

    @Test func themesWithEqualCountsAreInAlphabeticalOrder() {
        let attempts = many("a", tried: 5, solved: 4, from: 0)
        let patterns = Dictionary(uniqueKeysWithValues: attempts.map { ($0.puzzle, Set(["skewer", "fork", "pin"])) })
        #expect(figures(attempts, patterns: patterns).themes.map(\.name) == ["fork", "pin", "skewer"])
    }

    @Test func percentagesAreRounded() {
        #expect(ThemeResult(name: "a", tried: 8, solved: 5).percent == 63)
        #expect(ThemeResult(name: "a", tried: 3, solved: 1).percent == 33)
        #expect(ThemeResult(name: "a", tried: 0, solved: 0).percent == 0)
    }

    // MARK: Days practised

    /// Every attempt makes its day a day of practice, whatever kind it is.
    @Test func daysWithAnyAttemptAreDaysOfPractice() {
        let attempts = [attempt("a", at: 1, on: "2026-12-01"), attempt("a", at: 2, kind: .again, on: "2026-12-04"),
                        attempt("b:12", at: 3, rating: nil, deviation: nil, kind: .own, on: "2026-12-31"),
                        attempt("c", at: 4, on: "2026-12-04"), attempt("d", at: 5, on: "2027-01-01")]
        let shown = figures(attempts)
        #expect(shown.practised == Set(["2026-12-01", "2026-12-04", "2026-12-31", "2027-01-01"].map { LocalDay($0)! }))
        let month = shown.practice(inMonthOf: LocalDay("2026-12-24")!)
        #expect(month.first == LocalDay("2026-12-01"))
        #expect(month.practised.count == 31 && month.count == 3)
        #expect(month.practised.indices.filter { month.practised[$0] } == [0, 3, 30])
        // 1 December 2026 is a Tuesday. Calendar counts from Sunday, which is 1.
        #expect(month.firstWeekday == 3)
    }

    @Test(arguments: [("2027-02-11", 28, 2), ("2028-02-29", 29, 3), ("2027-04-30", 30, 5), ("1969-12-31", 31, 2)])
    func monthsHaveTheirOwnLength(date: String, length: Int, weekday: Int) {
        let month = figures([]).practice(inMonthOf: LocalDay(date)!)
        #expect(month.practised.count == length && month.firstWeekday == weekday && month.count == 0)
    }

    @Test func aDayKnowsItsPartsAndItsNoon() {
        let date = LocalDay("2027-03-14")!, zone = TimeZone(identifier: "America/New_York")!
        #expect(date.year == 2027 && date.month == 3 && date.dayOfMonth == 14)
        // Summer time began that night.
        #expect(date.noon(in: zone) == (try! Date("2027-03-14T16:00:00Z", strategy: .iso8601)))
        #expect(LocalDay(date.noon(in: zone), in: zone) == date)
    }

    // MARK: Damaged and half-synced records

    /// Your other device's attempts may arrive in any order.
    @Test func theOrderOfArrivalDoesNotMatter() {
        let attempts = (0..<60).map { attempt("p\($0 % 45)", at: $0 * day / 3 + 1, solved: $0 % 3 > 0, device: $0 % 2 == 0 ? "a" : "b") }
        let patterns = Dictionary(uniqueKeysWithValues: (0..<45).map { ("p\($0)", Set([["pin", "fork", "skewer"][$0 % 3]])) })
        let whole = figures(attempts, patterns: patterns, games: evenGames(12))
        var random = Seeded(4)
        #expect(figures(attempts.shuffled(using: &random), patterns: patterns, games: evenGames(12).shuffled(using: &random)) == whole)
        #expect(!whole.themes.isEmpty && whole.curve.count == 15)
    }

    @Test func impossibleTimesAndRatingsDoNoHarm() {
        let odd = [attempt("a", at: .min, on: "2027-01-01"), attempt("b", at: .max, on: "2027-01-02"),
                   attempt("c", at: 5, rating: .max, deviation: .max), attempt("d", at: 6, rating: .min, deviation: .min),
                   attempt("e", at: 7, rating: 0, deviation: 0)]
        let shown = figures(odd + [attempt("f", at: 8)])
        #expect(shown.puzzleRating.map((400...3000).contains) == true)
        #expect(shown.practised.count == 3)
    }
}
