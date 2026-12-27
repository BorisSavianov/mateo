/// How you did at the puzzles with one pattern, such as a fork.
public struct ThemeResult: Sendable, Hashable {
    /// The pattern's name in the collection, not the words for the screen.
    public let name: String
    public let tried: Int
    public let solved: Int

    public init(name: String, tried: Int, solved: Int) {
        self.name = name
        self.tried = tried
        self.solved = solved
    }

    public var percent: Int { tried > 0 ? Int((Double(solved) * 100 / Double(tried)).rounded()) : 0 }
}

/// The days of practice in one month, for a calendar.
public struct PracticeMonth: Sendable, Hashable {
    /// The first of the month.
    public let first: LocalDay
    /// For each day of the month, whether you practised.
    public let practised: [Bool]

    /// The weekday of the first, counted as `Calendar` does: 1 is Sunday.
    public var firstWeekday: Int { first.weekday }
    public var count: Int { practised.count { $0 } }
}

/// Everything the Progress screen shows. It's worked out from the stored attempts and games each time, so two
/// devices with the same records show the same figures.
public struct ProgressFigures: Sendable, Hashable {
    /// Where your puzzle rating stood after a day's last rated puzzle.
    public struct RatingPoint: Sendable, Hashable {
        public let day: LocalDay
        public let rating: Int
    }

    /// Fewer puzzles say nothing about a pattern.
    private static let puzzlesNeeded = 5

    /// Nil before the first rated puzzle.
    public let puzzleRating: Int?
    /// One point for each day with a rated puzzle, in order.
    public let curve: [RatingPoint]
    /// The patterns you've met in at least five puzzles, the most frequent first.
    public let themes: [ThemeResult]
    /// Every day with at least one attempt of any kind.
    public let practised: Set<LocalDay>
    public let strength: StrengthEstimate

    /// `patterns` gives the names of the patterns for each puzzle of the collection you've tried. A puzzle that's
    /// missing there counts for no theme.
    public init(attempts: [Attempt], starts: [ChosenStart], patterns: [String: Set<String>], games: [CountedGame],
                entered: [EnteredRating]) {
        let history = RatingHistory(attempts: attempts, starts: starts)
        puzzleRating = history.points.isEmpty ? nil : Int(history.current.rating.rounded())

        var last: [LocalDay: Double] = [:], results: [String: (tried: Int, solved: Int)] = [:]
        // The rated attempts are the first tries, before you knew the solution.
        for point in history.points {
            last[point.attempt.day] = point.after.rating
            for pattern in patterns[point.attempt.puzzle] ?? [] {
                let (tried, solved) = results[pattern] ?? (0, 0)
                results[pattern] = (tried + 1, solved + (point.attempt.solved ? 1 : 0))
            }
        }
        curve = last.map { RatingPoint(day: $0.key, rating: Int($0.value.rounded())) }.sorted { $0.day < $1.day }
        themes = results.filter { $0.value.tried >= Self.puzzlesNeeded }
            .map { ThemeResult(name: $0.key, tried: $0.value.tried, solved: $0.value.solved) }
            .sorted { ($1.tried, $0.name) < ($0.tried, $1.name) }
        practised = Set(attempts.map(\.day))
        strength = StrengthEstimate(games: games, entered: entered)
    }

    /// The month around `day`, such as today.
    public func practice(inMonthOf day: LocalDay) -> PracticeMonth {
        let first = day.adding(1 - day.dayOfMonth), next = first.adding(31)
        let length = next.adding(1 - next.dayOfMonth).days(since: first)
        return PracticeMonth(first: first, practised: (0..<length).map { practised.contains(first.adding($0)) })
    }
}
