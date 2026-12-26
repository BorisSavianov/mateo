import Foundation
import Testing
@testable import Training

@Suite struct MissedPuzzleTests {
    private static let source: Collection = {
        var collection = Collection()
        collection.add(5, rated: 1000)
        return collection
    }()

    private func due(_ date: String, _ attempts: [Attempt], own: [String] = []) throws -> [String] {
        try MissedPuzzles.due(on: LocalDay(date)!, attempts: attempts, own: own, from: Self.source).map(\.puzzle)
    }

    private func missed(_ puzzle: String = "1000-0", on date: String = "2027-01-05", at stamp: Int = 1, kind: Attempt.Kind = .session) -> Attempt {
        attempt(puzzle, at: stamp, solved: false, kind: kind, on: date)
    }

    @Test func returnsOnTheThirdDayAndNotBefore() throws {
        for date in ["2027-01-05", "2027-01-06", "2027-01-07", "2027-01-01"] {
            #expect(try due(date, [missed()]) == [])
        }
        #expect(try due("2027-01-08", [missed()]) == ["1000-0"])
        #expect(try due("2027-03-01", [missed()]) == ["1000-0"])
    }

    /// The dates count, not the hours: a miss just before midnight is due just as soon.
    @Test(arguments: [
        ("America/New_York", "2027-03-12T23:59:00-05:00", "2027-03-15T00:00:00-04:00"),  // 71 hours less
        ("America/New_York", "2027-11-05T00:01:00-04:00", "2027-11-08T00:00:00-05:00"),
        ("Europe/London", "2027-03-27T23:59:00+00:00", "2027-03-30T00:00:00+01:00"),
        ("Pacific/Kiritimati", "2027-01-05T23:59:00+14:00", "2027-01-08T00:00:00+14:00"),
    ])
    func countsLocalDates(zone: String, missedAt: String, dueFrom: String) throws {
        let zone = TimeZone(identifier: zone)!
        let then = try Date(missedAt, strategy: .iso8601), from = try Date(dueFrom, strategy: .iso8601)
        let attempts = [missed(on: LocalDay(then, in: zone).description)]
        #expect(try due(LocalDay(from, in: zone).description, attempts) == ["1000-0"])
        #expect(try due(LocalDay(from - 1, in: zone).description, attempts) == [])
    }

    @Test func leavesOnceSolved() throws {
        let solved = attempt("1000-0", at: 2, kind: .again, on: "2027-01-08")
        #expect(try due("2027-01-08", [missed(), solved]) == [])
        #expect(try due("2028-01-01", [solved, missed()]) == [])
    }

    @Test func missedAgainItWaitsThreeMoreDays() throws {
        let attempts = [missed(), missed(on: "2027-01-09", at: 2, kind: .again)]
        #expect(try due("2027-01-11", attempts) == [])
        #expect(try due("2027-01-12", attempts.reversed()) == ["1000-0"])
    }

    /// The stamp decides which attempt is the latest, whatever the dates say.
    @Test func theLatestAttemptByStampDecides() throws {
        let attempts = [
            attempt("1000-0", at: 9, on: "2027-01-02"),
            missed(on: "2027-01-05", at: 3),
        ]
        #expect(try due("2027-02-01", attempts) == [])
    }

    @Test func aPuzzleFromYourOwnGameIsDueAtOnce() throws {
        #expect(try due("2027-01-01", [], own: ["game:41", "game:12"]) == ["game:41", "game:12"])
    }

    @Test func thenItFollowsTheSameRule() throws {
        let solved = attempt("game:41", at: 1, kind: .own, on: "2027-01-05")
        #expect(try due("2027-02-01", [solved], own: ["game:41"]) == [])
        let failed = missed("game:41", kind: .own)
        #expect(try due("2027-01-07", [failed], own: ["game:41"]) == [])
        #expect(try due("2027-01-08", [failed], own: ["game:41"]) == ["game:41"])
    }

    /// Its game was deleted, so the puzzle is no longer in the list of your own.
    @Test func skipsAPuzzleWhoseGameIsGone() throws {
        #expect(try due("2027-02-01", [missed("game:41", kind: .own)]) == [])
    }

    @Test func skipsAPuzzleThatCantBeFound() throws {
        #expect(try due("2027-02-01", [missed("gone0"), missed("1000-1", at: 2)]) == ["1000-1"])
    }

    @Test func listsTheLongestDueFirstAndUntriedOwnOnesLast() throws {
        let attempts = [
            missed("1000-2", on: "2027-01-07", at: 3),
            missed("1000-1", on: "2027-01-05", at: 2),
            missed("1000-0", on: "2027-01-05", at: 1),
        ]
        let list = try MissedPuzzles.due(on: LocalDay("2027-02-01")!, attempts: attempts, own: ["game:3"], from: Self.source)
        #expect(list.map(\.puzzle) == ["1000-0", "1000-1", "1000-2", "game:3"])
        #expect(list.map(\.since?.description) == ["2027-01-08", "2027-01-08", "2027-01-10", nil])
    }
}
