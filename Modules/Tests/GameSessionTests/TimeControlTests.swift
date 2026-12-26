import GameSession
import Testing

@Suite struct TimeControlTests {
    @Test func readsAndWritesPGNNotation() {
        #expect(TimeControl("600+5") == TimeControl(base: 600, increment: 5))
        #expect(TimeControl("600") == TimeControl(base: 600, increment: 0))
        #expect(TimeControl(base: 600, increment: 0)?.notation == "600+0")
        #expect(TimeControl(base: 5400, increment: 30)?.notation == "5400+30")
    }

    @Test(arguments: ["", "+", "600+", "+5", "a+5", "600+5+1", "0+5", "-60+0", "10801+0", "600+61", "600+-1", " 600+5", "99999999999999999999+0"])
    func refusesWhatIsNoTimeControl(text: String) {
        #expect(TimeControl(text) == nil)
    }

    @Test func customTimesReachThreeHoursAndAMinuteAMove() {
        #expect(TimeControl(base: 10800, increment: 60) != nil)
        #expect(TimeControl(base: 10801, increment: 0) == nil)
        #expect(TimeControl(base: 60, increment: 61) == nil)
    }

    @Test func offersTheApprovedTimes() {
        #expect(TimeControl.main.map(\.notation) == ["180+0", "600+0", "1800+0"])
        #expect(TimeControl.other.map(\.notation) == ["60+0", "120+1", "180+2", "300+0", "900+10", "5400+30"])
        #expect(TimeControl.preselected.notation == "600+0")
    }
}
