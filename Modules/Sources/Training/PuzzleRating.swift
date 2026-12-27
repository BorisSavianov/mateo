import Foundation

/// Your puzzle rating by Glicko-1, with how uncertain it is (data reference, section 16).
public struct PuzzleRating: Sendable, Hashable {
    /// One puzzle played against: its rating and deviation, and 1 for solved or 0 for not.
    public struct Played: Sendable, Hashable {
        public var rating: Double
        public var deviation: Double
        public var score: Double

        public init(rating: Double, deviation: Double, score: Double) {
            self.rating = rating
            self.deviation = deviation
            self.score = score
        }
    }

    public static let ratings = 400.0...3000.0
    public static let deviations = 75.0...350.0

    public var rating: Double
    public var deviation: Double

    public init(rating: Double, deviation: Double) {
        self.rating = rating
        self.deviation = deviation
    }

    /// The rating after one rating period. The app's periods hold one puzzle each.
    public func playing(_ puzzles: [Played]) -> PuzzleRating {
        let q = log(10.0) / 400
        var information = 0.0, surprise = 0.0
        for puzzle in puzzles {
            let g = 1 / (1 + 3 * q * q * puzzle.deviation * puzzle.deviation / (Double.pi * Double.pi)).squareRoot()
            let expected = 1 / (1 + pow(10, -g * (rating - puzzle.rating) / 400))
            information += q * q * g * g * expected * (1 - expected)
            surprise += g * (puzzle.score - expected)
        }
        let precision = 1 / (deviation * deviation) + information
        return PuzzleRating(
            rating: (rating + q / precision * surprise).clamped(to: Self.ratings),
            deviation: max((1 / precision).squareRoot(), Self.deviations.lowerBound)
        )
    }

    /// The uncertainty grows while you don't play. `days` counts with fractions.
    public func rested(days: Double) -> PuzzleRating {
        let grown = (deviation * deviation + 46.2 * max(days, 0)).squareRoot()
        return PuzzleRating(rating: rating, deviation: min(grown, Self.deviations.upperBound))
    }
}

/// Your rating through time, worked out from the stored attempts. Both devices replay the same attempts
/// in the same order, so both get the same figures.
public struct RatingHistory: Sendable, Hashable {
    /// One rated attempt: the rating just before it, after any break, and just after it.
    public struct Point: Sendable, Hashable {
        public let attempt: Attempt
        public let before: PuzzleRating
        public let after: PuzzleRating
    }

    public let start: PuzzleRating
    public let points: [Point]
    public var current: PuzzleRating { points.last?.after ?? start }

    public init(attempts: [Attempt], starts: [ChosenStart]) {
        let chosen = starts.min { ($0.stamp, $0.rating) < ($1.stamp, $1.rating) }
        let start = PuzzleRating(
            rating: Double(chosen?.rating ?? 1200).clamped(to: PuzzleRating.ratings),
            deviation: PuzzleRating.deviations.upperBound
        )

        var tried: Set<String> = []
        var rating = start
        var last: Stamp?
        var points: [Point] = []
        for attempt in attempts.inOrder() {
            // Only the first attempt at a puzzle can count, whatever its kind.
            guard tried.insert(attempt.puzzle).inserted, attempt.kind == .session || attempt.kind == .daily,
                  let puzzle = attempt.rating, let deviation = attempt.deviation else { continue }
            if let last {
                rating = rating.rested(days: (Double(attempt.stamp.milliseconds) - Double(last.milliseconds)) / 86_400_000)
            }
            let played = PuzzleRating.Played(
                rating: Double(puzzle), deviation: Double(deviation), score: attempt.solved ? 1 : 0
            )
            let after = rating.playing([played])
            points.append(Point(attempt: attempt, before: rating, after: after))
            rating = after
            last = attempt.stamp
        }
        self.start = start
        self.points = points
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double { min(max(self, range.lowerBound), range.upperBound) }
}
