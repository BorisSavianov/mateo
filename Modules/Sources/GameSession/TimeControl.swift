/// Time for each side and the increment for each move, both in seconds.
public struct TimeControl: Sendable, Hashable {
    public let base: Int
    public let increment: Int

    /// Up to three hours, with up to a minute a move.
    public init?(base: Int, increment: Int) {
        guard (1...10_800).contains(base), (0...60).contains(increment) else { return nil }
        self.base = base
        self.increment = increment
    }

    /// PGN's notation, such as `600+5` or `600`.
    public init?(_ notation: some StringProtocol) {
        guard notation.utf8.allSatisfy({ (48...57).contains($0) || $0 == 43 }) else { return nil }
        let parts = notation.split(separator: "+", omittingEmptySubsequences: false)
        guard parts.count <= 2, let base = Int(parts[0]), let increment = parts.count == 2 ? Int(parts[1]) : 0 else { return nil }
        self.init(base: base, increment: increment)
    }

    private init(minutes: Int, _ increment: Int = 0) {
        base = minutes * 60
        self.increment = increment
    }

    public var notation: String { "\(base)+\(increment)" }

    /// What a new game offers first, and under "Other".
    public static let main = [TimeControl(minutes: 3), TimeControl(minutes: 10), TimeControl(minutes: 30)]
    public static let other = [TimeControl(minutes: 1), TimeControl(minutes: 2, 1), TimeControl(minutes: 3, 2),
                               TimeControl(minutes: 5), TimeControl(minutes: 15, 10), TimeControl(minutes: 90, 30)]
    public static let preselected = TimeControl(minutes: 10)
}
