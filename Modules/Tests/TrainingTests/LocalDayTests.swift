import Foundation
import Testing
@testable import Training

@Suite struct LocalDayTests {
    private func instant(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }
    private func zone(_ name: String) -> TimeZone { TimeZone(identifier: name)! }

    @Test func readsAndWritesTheRecordsForm() {
        #expect(LocalDay("2026-12-26")?.description == "2026-12-26")
        #expect(LocalDay("0999-01-05")?.description == "0999-01-05")
        #expect(LocalDay("2028-02-29") != nil)
    }

    @Test(arguments: ["2027-02-29", "2027-13-01", "2027-00-10", "2027-1-05", "27-01-05", "2027/01/05", "2027-01-05x", "+027-01-05", "", "0000-01-01", "2100-02-29", "2027-01-00", "٢٠٢٧-01-05", "2027-01-0é"])
    func refusesWhatIsNoDate(text: String) {
        #expect(LocalDay(text) == nil)
    }

    @Test func isTheDateOnTheDevicesOwnCalendar() {
        let moment = instant("2027-03-15T11:30:00Z")
        #expect(LocalDay(moment, in: utc).description == "2027-03-15")
        #expect(LocalDay(moment, in: zone("Pacific/Kiritimati")).description == "2027-03-16")
        #expect(LocalDay(instant("2027-03-15T02:30:00Z"), in: zone("America/New_York")).description == "2027-03-14")
    }

    /// Days are counted on the calendar, so a day of 23 or 25 hours is one day like any other.
    @Test(arguments: ["America/New_York", "Europe/London", "Australia/Lord_Howe"])
    func countsDaysAcrossDaylightSaving(name: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone(name)
        let first = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 0, minute: 10))!
        let last = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 23, minute: 50))!
        for offset in 0..<400 {
            for base in [first, last] {
                let later = calendar.date(byAdding: .day, value: offset, to: base)!
                let day = LocalDay(later, in: calendar.timeZone)
                #expect(day.days(since: LocalDay("2027-01-01")!) == offset)
                #expect(day == LocalDay("2027-01-01")!.adding(offset))
            }
        }
    }

    @Test func isOrderedAndCrossesMonthsAndYears() {
        #expect(LocalDay("2027-12-31")!.adding(1).description == "2028-01-01")
        #expect(LocalDay("2028-03-01")!.adding(-1).description == "2028-02-29")
        #expect(LocalDay("2027-09-30")! < LocalDay("2027-10-01")!)
        #expect(LocalDay("2028-01-01")!.days(since: LocalDay("2027-01-01")!) == 365)
    }

    /// The app counts days itself, because `Calendar` takes 20 microseconds for each date.
    @Test func agreesWithCalendarOnEveryDayOfTwoCenturies() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        for number in stride(from: -36_600, through: 47_500, by: 1) {
            let date = Date(timeIntervalSince1970: Double(number) * 86_400 + 43_200)
            let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date), day = LocalDay("1970-01-01")!.adding(number)
            guard day.year == parts.year, day.month == parts.month, day.dayOfMonth == parts.day, day.weekday == parts.weekday,
                  LocalDay(day.description) == day, LocalDay(date, in: .gmt) == day else {
                Issue.record("\(day) isn't \(date)")
                return
            }
        }
    }
}
