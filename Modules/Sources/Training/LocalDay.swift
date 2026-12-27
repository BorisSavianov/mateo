import Foundation

/// A date on the Gregorian calendar without a time, as a day record names it: `2027-01-05`. Which date
/// a moment falls on depends on the time zone; after that, days are only counted, so daylight saving
/// can't shift anything.
public struct LocalDay: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// Days since 1 January 1970.
    private let number: Int

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private init(number: Int) { self.number = number }

    public init(_ date: Date, in timeZone: TimeZone) {
        var local = Self.calendar
        local.timeZone = timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        number = Self.number(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    public init?(_ text: some StringProtocol) {
        let letters = Array(text.utf8), dash = UInt8(ascii: "-")
        guard letters.count == 10, letters[4] == dash, letters[7] == dash else { return nil }
        var figures: [Int] = []
        for range in [0..<4, 5..<7, 8..<10] {
            guard letters[range].allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else { return nil }
            figures.append(letters[range].reduce(0) { $0 * 10 + Int($1 - UInt8(ascii: "0")) })
        }
        guard figures[0] >= 1, (1...12).contains(figures[1]), (1...31).contains(figures[2]) else { return nil }
        self.init(number: Self.number(year: figures[0], month: figures[1], day: figures[2]))
        // 30 February would be a day in March.
        guard parts.month == figures[1] else { return nil }
    }

    public var description: String {
        let (year, month, day) = parts
        func padded(_ figure: Int, _ length: Int) -> String {
            let text = String(figure)
            return String(repeating: "0", count: max(length - text.count, 0)) + text
        }
        return "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))"
    }

    public var year: Int { parts.year }
    /// 1 to 12.
    public var month: Int { parts.month }
    public var dayOfMonth: Int { parts.day }
    /// Counted as `Calendar` does: 1 is Sunday. 1 January 1970 was a Thursday.
    public var weekday: Int { Self.split(number + 4, by: 7).rest + 1 }

    /// A moment of this day in a time zone, for a chart or a formatter that wants a date.
    public func noon(in timeZone: TimeZone) -> Date {
        var local = Self.calendar
        local.timeZone = timeZone
        return local.date(from: DateComponents(year: year, month: month, day: dayOfMonth, hour: 12))!
    }

    // Days are counted in years that begin in March, so that a leap day is the last of its year. Four hundred of
    // them have 146,097 days, and the days before a month follow from (153 × month + 2) ÷ 5. 719,468 days lie
    // between 1 March of the year 0 and 1 January 1970.

    private static func number(year: Int, month: Int, day: Int) -> Int {
        let (era, yearOfEra) = split(month > 2 ? year : year - 1, by: 400), fromMarch = (month + 9) % 12
        return era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + (153 * fromMarch + 2) / 5 + day - 1 - 719_468
    }

    private var parts: (year: Int, month: Int, day: Int) {
        let (era, day) = Self.split(number + 719_468, by: 146_097)
        let year = (day - day / 1460 + day / 36_524 - day / 146_096) / 365
        let dayOfYear = day - (365 * year + year / 4 - year / 100), fromMarch = (5 * dayOfYear + 2) / 153
        let month = fromMarch < 10 ? fromMarch + 3 : fromMarch - 9
        return (era * 400 + year + (month <= 2 ? 1 : 0), month, dayOfYear - (153 * fromMarch + 2) / 5 + 1)
    }

    /// Division that rounds down, also for days before 1970.
    private static func split(_ value: Int, by divisor: Int) -> (whole: Int, rest: Int) {
        let rest = (value % divisor + divisor) % divisor
        return ((value - rest) / divisor, rest)
    }

    public func days(since other: LocalDay) -> Int { number - other.number }
    public func adding(_ days: Int) -> LocalDay { LocalDay(number: number + days) }
    public static func < (a: LocalDay, b: LocalDay) -> Bool { a.number < b.number }
}
