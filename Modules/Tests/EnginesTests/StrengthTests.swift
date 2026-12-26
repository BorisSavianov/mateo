import Engines
import Testing

@Suite struct StrengthTests {
    /// The example in the data reference, section 13, and the ends of the table.
    @Test(arguments: [(1000, 1067), (600, 600), (2050, 2200), (925, 1000), (1200, 1300), (100, 600), (3000, 2200)])
    func theSettingFollowsTheTable(label: Int, setting: Int) { #expect(ComputerOpponent.setting(forLabel: label) == setting) }

    @Test func aHigherRatingIsAHigherSetting() {
        let settings = ComputerOpponent.strengths.map { ComputerOpponent.setting(forLabel: $0) }
        #expect(settings.count == 30 && zip(settings, settings.dropFirst()).allSatisfy { $0 < $1 })
    }
}
