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
        self.init(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    public init?(_ text: some StringProtocol) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2], parts.allSatisfy({ $0.allSatisfy(("0"..."9").contains) }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        self.init(year: year, month: month, day: day)
        // Foundation rolls 30 February over into March.
        guard description == text else { return nil }
    }

    private init(year: Int, month: Int, day: Int) {
        let noon = Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        number = Int((noon.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    public var description: String {
        let parts = parts
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    public var year: Int { parts.year! }
    /// 1 to 12.
    public var month: Int { parts.month! }
    public var dayOfMonth: Int { parts.day! }
    /// Counted as `Calendar` does: 1 is Sunday.
    public var weekday: Int { parts.weekday! }

    /// A moment of this day in a time zone, for a chart or a formatter that wants a date.
    public func noon(in timeZone: TimeZone) -> Date {
        var local = Self.calendar
        local.timeZone = timeZone
        return local.date(from: DateComponents(year: year, month: month, day: dayOfMonth, hour: 12))!
    }

    private var parts: DateComponents {
        let noon = Date(timeIntervalSince1970: Double(number) * 86_400 + 43_200)
        return Self.calendar.dateComponents([.year, .month, .day, .weekday], from: noon)
    }

    public func days(since other: LocalDay) -> Int { number - other.number }
    public func adding(_ days: Int) -> LocalDay { LocalDay(number: number + days) }
    public static func < (a: LocalDay, b: LocalDay) -> Bool { a.number < b.number }
}
