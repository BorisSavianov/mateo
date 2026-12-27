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

    // MARK: Labels that correct themselves

    /// The table of the data reference at its points, halfway between two of them, and past its ends.
    @Test(arguments: [(600, 600), (800, 750), (1000, 925), (1200, 1150), (1400, 1250), (1600, 1400), (1800, 1550), (2000, 1750), (2200, 2050),
                      (700, 675), (1100, 1037.5), (0, 600), (9999, 2050)] as [(Int, Double)])
    func theBaseLabelIsReadFromTheTable(setting: Int, label: Double) {
        #expect(ComputerOpponent.baseLabel(ofSetting: setting) == label)
    }

    @Test func onlyTrickyIsStrongerThanNatural() {
        #expect(Style.allCases.map { ComputerOpponent.baseLabel(ofSetting: 1000, style: $0) } == [925, 925, 925, 975])
    }

    /// A chosen label, its setting and back again, for every style and shift. Tricky's lowest stops lie below the
    /// table and are left out.
    @Test(arguments: Style.allCases, [0, 37.4, -63, 180, -211.5])
    func aChosenLabelIsTheOneShown(style: Style, shift: Double) {
        for label in ComputerOpponent.strengths(shift: shift) where Double(label) - shift - (style == .tricky ? 50 : 0) >= 600 {
            let setting = ComputerOpponent.setting(forLabel: label, style: style, shift: shift)
            #expect(ComputerOpponent.label(ofSetting: setting, style: style, shift: shift) == label)
        }
    }

    @Test func aHigherShiftMeansAWeakerSettingForTheSameLabel() {
        #expect(ComputerOpponent.setting(forLabel: 1000, shift: 75) == 1000)
        #expect(ComputerOpponent.setting(forLabel: 1000, style: .tricky, shift: 25) == 1000)
        #expect(ComputerOpponent.label(ofSetting: 1000, shift: 75) == 1000)
        #expect(ComputerOpponent.label(ofSetting: 1067) == 1000)
    }

    /// Every stop is one the opponents can play at.
    @Test(arguments: [(0, 600, 2050), (100, 700, 2150), (-80, 550, 1950), (30, 650, 2050)] as [(Double, Int, Int)])
    func theOfferedRatingsMoveWithTheShift(shift: Double, first: Int, last: Int) {
        let offered = ComputerOpponent.strengths(shift: shift)
        #expect(offered.first == first && offered.last == last)
        #expect(zip(offered, offered.dropFirst()).allSatisfy { $1 - $0 == 50 })
    }

    @Test func withoutAShiftNothingChanges() {
        #expect(ComputerOpponent.strengths(shift: 0) == Array(ComputerOpponent.strengths))
    }
}
