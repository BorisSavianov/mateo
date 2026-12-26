/// Where puzzles come from: the app's own file, or a test's. The collection and the daily list never
/// change under the rules here (data reference, section 16).
public protocol PuzzleSource {
    /// The IDs of the daily list, in its fixed order.
    var dailyList: [String] { get throws }
    /// The IDs of the puzzles rated within `ratings`, daily ones included, in an order that doesn't change.
    func puzzles(rated ratings: ClosedRange<Int>) throws -> [String]
    /// The names of the puzzle's patterns, such as a fork. Other themes don't belong here.
    func patterns(of puzzle: String) throws -> Set<String>
    func contains(_ puzzle: String) throws -> Bool
}

/// Which puzzle comes next.
public enum PuzzleChoice {
    private static let session = 10
    private static let enough = 50
    private static let step = 50
    /// Wider than any rating in the collection, so that widening ends.
    private static let everything = 0...4000

    /// The next puzzles of a session: drawn from those you haven't tried, 50 to 250 points below your
    /// rating, without the daily ones. Fewer than ten only if the whole collection has fewer left.
    ///
    /// No two in a row share a pattern, counting from `previous`, the puzzle shown last, unless every
    /// puzzle left shares one.
    public static func nextTen(
        rating: Double, tried: Set<String>, after previous: String? = nil, from source: some PuzzleSource,
        using generator: inout some RandomNumberGenerator
    ) throws -> [String] {
        let excluded = tried.union(try source.dailyList)
        func left(_ range: ClosedRange<Int>) throws -> [String] {
            try source.puzzles(rated: range).filter { !excluded.contains($0) }
        }

        let shown = Int(rating.rounded())
        var lower = shown - 250, upper = shown - 50
        var pool = try left(lower...upper)
        while pool.count < enough, lower > everything.lowerBound || upper < everything.upperBound {
            pool += try left(lower - step...lower - 1)
            pool += try left(upper + 1...upper + step)
            lower -= step
            upper += step
        }

        var chosen: [String] = []
        var patterns = try previous.map { try source.patterns(of: $0) } ?? []
        while chosen.count < session, !pool.isEmpty {
            // Draw until one differs from the last. Those that don't are put aside for this draw only.
            var open = pool.count
            var index = Int.random(in: 0..<open, using: &generator)
            while try !source.patterns(of: pool[index]).isDisjoint(with: patterns) {
                open -= 1
                pool.swapAt(index, open)
                guard open > 0 else {
                    index = Int.random(in: 0..<pool.count, using: &generator)
                    break
                }
                index = Int.random(in: 0..<open, using: &generator)
            }
            let puzzle = pool.remove(at: index)
            patterns = try source.patterns(of: puzzle)
            chosen.append(puzzle)
        }
        return chosen
    }

    /// Today's place in the daily list: the days since 1 January 2027, going round after 2,000.
    public static func dailyNumber(on day: LocalDay) -> Int {
        let remainder = day.days(since: LocalDay("2027-01-01")!) % 2000
        return remainder < 0 ? remainder + 2000 : remainder
    }

    public static func daily(on day: LocalDay, from source: some PuzzleSource) throws -> String? {
        let list = try source.dailyList
        let number = dailyNumber(on: day)
        return list.indices.contains(number) ? list[number] : nil
    }
}
