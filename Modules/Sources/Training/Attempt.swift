/// One attempt at a puzzle, as a day record keeps it. It is written once and never changes.
public struct Attempt: Sendable, Hashable {
    /// `how` in the record: in a session, as the daily puzzle, a returned one, or from your own game.
    public enum Kind: String, Sendable, CaseIterable { case session, daily, again, own }

    /// The Lichess puzzle's ID, or `<record ID>:<half-move>` for a puzzle from your own game.
    public var puzzle: String
    /// The puzzle's rating and deviation at that moment. A puzzle from your own game has none.
    public var rating: Int?
    public var deviation: Int?
    /// Every move was right.
    public var solved: Bool
    /// The first wrong move. Nil if the puzzle was solved or the solution was shown.
    public var wrong: String?
    public var milliseconds: Int
    public var kind: Kind
    public var stamp: Stamp
    /// The device's local date when it was written.
    public var day: LocalDay

    public init(
        puzzle: String, rating: Int?, deviation: Int?, solved: Bool, wrong: String?, milliseconds: Int,
        kind: Kind, stamp: Stamp, day: LocalDay
    ) {
        self.puzzle = puzzle
        self.rating = rating
        self.deviation = deviation
        self.solved = solved
        self.wrong = wrong
        self.milliseconds = milliseconds
        self.kind = kind
        self.stamp = stamp
        self.day = day
    }
}

/// The puzzle rating you chose to start at.
public struct ChosenStart: Sendable, Hashable {
    public var rating: Int
    public var stamp: Stamp

    public init(rating: Int, stamp: Stamp) {
        self.rating = rating
        self.stamp = stamp
    }

    /// The app asks before your first puzzle, and never again once there's a start or an attempt.
    public static func isNeeded(starts: [ChosenStart], attempts: [Attempt]) -> Bool {
        starts.isEmpty && attempts.isEmpty
    }
}

extension [Attempt] {
    /// By stamp, the order in which attempts are replayed. Stamps don't repeat, but the other fields
    /// settle a tie too, so that the order of arrival can never matter.
    func inOrder() -> [Attempt] {
        sorted { a, b in
            if a.stamp != b.stamp { return a.stamp < b.stamp }
            if a.puzzle != b.puzzle { return a.puzzle < b.puzzle }
            return (a.kind.rawValue, a.solved ? 1 : 0, a.wrong ?? "", a.milliseconds, a.rating ?? 0, a.deviation ?? 0)
                < (b.kind.rawValue, b.solved ? 1 : 0, b.wrong ?? "", b.milliseconds, b.rating ?? 0, b.deviation ?? 0)
        }
    }
}
