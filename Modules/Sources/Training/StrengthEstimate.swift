/// A finished game that counts toward your strength estimate (data reference, section 13).
public struct CountedGame: Sendable, Hashable {
    /// The game's record ID.
    public var id: String
    /// The opponent's base label: the rating its setting and style stand for, before any shift and not rounded.
    public var opponent: Double
    /// 1 for a win, 0.5 for a draw, 0 for a loss.
    public var score: Double
    /// When it ended, in milliseconds since 1970. 0 if the record doesn't say.
    public var ended: Int

    public init(id: String, opponent: Double, score: Double, ended: Int) {
        self.id = id
        self.opponent = opponent
        self.score = score
        self.ended = ended
    }
}

/// Your Chess.com rapid rating as you entered it, or nil where you cleared the field.
public struct EnteredRating: Sendable, Hashable {
    /// What the field takes. Chess.com goes no lower than 100.
    public static let ratings = 100...3500

    public var rating: Int?
    public var stamp: Stamp

    public init(rating: Int?, stamp: Stamp) {
        self.rating = rating
        self.stamp = stamp
    }

    /// The one that counts now. An entry outside `ratings` is passed over.
    public static func current(of entries: [EnteredRating]) -> Int? {
        entries.filter { $0.rating.map(ratings.contains) ?? true }
            .max { ($0.stamp, $0.rating ?? 0) < ($1.stamp, $1.rating ?? 0) }?.rating
    }
}

/// The quiet estimate of your strength from your counted games against the computer (D-009), and how far your
/// Chess.com rating moves all opponents' labels (A-017).
public struct StrengthEstimate: Sendable, Hashable {
    /// Fewer say too little to show anything.
    public static let gamesNeeded = 10
    private static let start = PuzzleRating(rating: 1000, deviation: PuzzleRating.deviations.upperBound)
    private static let labelDeviation = 100.0

    /// How many games count.
    public let games: Int
    /// The estimate on the scale of the base labels. It isn't shown: `rating` and `range` are.
    public let onAppsScale: PuzzleRating
    /// What to add to every base label. 0 without ten games and a Chess.com rating.
    public let shift: Double

    public init(games: [CountedGame], entered: [EnteredRating]) {
        // One without a usable opponent or score can only come from damage.
        let counted = games.filter { $0.opponent.isFinite && (0...1).contains($0.score) }
            .sorted { ($0.ended, $0.id) < ($1.ended, $1.id) }
        var estimate = Self.start, last = 0
        for game in counted {
            if last > 0 { estimate = estimate.rested(days: (Double(game.ended) - Double(last)) / 86_400_000) }
            estimate = estimate.playing([.init(rating: game.opponent, deviation: Self.labelDeviation, score: game.score)])
            last = game.ended
        }
        self.games = counted.count
        onAppsScale = estimate

        if counted.count >= Self.gamesNeeded, let yours = EnteredRating.current(of: entered) {
            let labels = 150.0 * 150, chessCom = 75.0 * 75
            shift = labels / (labels + estimate.deviation * estimate.deviation + chessCom) * (Double(yours) - estimate.rating)
        } else {
            shift = 0
        }
    }

    public var missingGames: Int { max(Self.gamesNeeded - games, 0) }

    /// Your strength for a calculation that needs one figure, such as a review's level. On a screen, show `range`.
    public var rating: Int? { missingGames == 0 ? Int(strength.rounded()) : nil }

    /// What to show: from about this to about that, in round figures. Nil until ten games count.
    public var range: ClosedRange<Int>? {
        guard missingGames == 0 else { return nil }
        func round(_ figure: Double) -> Int { Int((figure / 10).rounded()) * 10 }
        return round(strength - onAppsScale.deviation)...round(strength + onAppsScale.deviation)
    }

    /// The rating, of those offered, against which you'd score about half. Nil until ten games count.
    public func suggestedOpponent(among offered: [Int]) -> Int? {
        guard missingGames == 0 else { return nil }
        return offered.min { (abs(Double($0) - strength), -$0) < (abs(Double($1) - strength), -$1) }
    }

    private var strength: Double { onAppsScale.rating + shift }
}
