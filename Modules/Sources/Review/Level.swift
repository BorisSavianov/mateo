/// The rating Maia-3 is given for a player, on Lichess's scale for blitz games, which it learned from
/// (data reference, section 3).
public enum Level {
    /// What a player counts as when nothing is known.
    public static let unknown = 1230
    private static let range = 600...2600
    /// The table's last row, and above it the same players' ratings elsewhere.
    private static let levels = [1080, 1230, 1380, 1620, 1880]
    private static let chessComRapid = [800, 1000, 1200, 1500, 1800]
    private static let chessComBlitz = [485, 710, 935, 1295, 1690]
    private static let lichessRapid = [1280, 1430, 1580, 1790, 2015]

    public enum Site: Sendable { case chessCom, lichess }

    public static func chessCom(_ rating: Int, blitz: Bool) -> Int { read(rating, from: blitz ? chessComBlitz : chessComRapid) }

    public static func lichess(_ rating: Int, blitz: Bool) -> Int { blitz ? within(rating) : read(rating, from: lichessRapid) }

    /// A game is blitz if its first time and forty increments come to less than ten minutes on Chess.com, or eight
    /// on Lichess. `clock` is PGN's notation; without one, or with another kind, the game counts as rapid.
    public static func isBlitz(clock: String?, on site: Site) -> Bool {
        let parts = (clock ?? "").split(separator: "+", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count <= 2, parts.allSatisfy({ $0 != nil }), let base = parts.first ?? nil else { return false }
        let increment = parts.count == 2 ? parts[1]! : 0
        return base + 40 * increment < (site == .chessCom ? 600 : 480)
    }

    /// Between the table's points, and beyond them in a straight line.
    private static func read(_ rating: Int, from column: [Int]) -> Int {
        let above = column.firstIndex { $0 > rating } ?? column.count - 1
        let right = max(1, above), left = right - 1
        let share = Double(rating - column[left]) / Double(column[right] - column[left])
        return within(Int((Double(levels[left]) + share * Double(levels[right] - levels[left])).rounded()))
    }

    private static func within(_ level: Int) -> Int { min(max(level, range.lowerBound), range.upperBound) }
}
