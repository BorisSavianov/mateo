import Testing
@testable import MateoTest

@Suite struct GameClockTests {
    @Test(arguments: [(600_000, "10:00"), (599_999, "10:00"), (599_000, "9:59"), (61_000, "1:01"), (60_000, "1:00"), (20_001, "0:21"),
                      (20_000, "20.0"), (19_999, "19.9"), (950, "0.9"), (0, "0.0"), (3_600_000, "1:00:00"), (5_399_500, "1:30:00")])
    func whatTheClockShows(left: Int, text: String) { #expect(GameClock.Reading.text(left) == text) }

    @Test func theRoomChangesOnlyWithTheNumberOfDigits() {
        func room(_ left: Int) -> String { GameClock.Reading(left: left, of: 600).room }
        #expect(room(465_000) == "0:00" && room(461_000) == "0:00" && room(600_000) == "00:00")
        #expect(room(19_900) == "00.0" && room(12_300) == "00.0" && room(9_900) == "0.0" && room(3_600_000) == "0:00:00")
    }

    /// The clock sleeps exactly until its words change: never through a change, and never for nothing.
    @Test func itWakesWhenTheWordsChange() {
        for left in Array(1...25_000) + Array(stride(from: 25_001, through: 700_000, by: 37)) {
            let wait = GameClock.untilNext(left)
            guard wait <= left else { continue }
            #expect(GameClock.Reading.text(left - wait + 1) == GameClock.Reading.text(left))
            #expect(GameClock.Reading.text(left - wait) != GameClock.Reading.text(left))
        }
    }

    @Test func onlyTheLastTenSecondsAreCounted() {
        #expect([600_000, 10_001, 10_000, 9_001, 9_000, 1_000, 1, 0].map { GameClock.lastSecond($0) } == [11, 11, 10, 10, 9, 1, 1, nil])
        #expect(GameClock.lastSecond(nil) == nil)
    }
}
