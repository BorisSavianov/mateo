/// A puzzle that's due.
public struct DuePuzzle: Sendable, Hashable {
    public let puzzle: String
    /// The first day it was due. Nil for one from your own game that you haven't tried.
    public let since: LocalDay?
}

/// Missed puzzles, which return until solved, and puzzles from your own games (data reference, section 16).
public enum MissedPuzzles {
    private static let wait = 3

    /// The puzzles due on `today`: the missed ones, longest due first, then your own untried ones in the
    /// order of `own`.
    ///
    /// `own` lists the puzzles from your side of your games. One from a deleted game isn't in it, and so
    /// isn't due. `source` leaves out a missed puzzle that the collection doesn't have.
    public static func due(
        on today: LocalDay, attempts: [Attempt], own: [String], from source: some PuzzleSource
    ) throws -> [DuePuzzle] {
        var latest: [String: Attempt] = [:]
        for attempt in attempts.inOrder() { latest[attempt.puzzle] = attempt }

        let yours = Set(own)
        let missed = latest.values
            .filter { !$0.solved && today >= $0.day.adding(wait) }
            .sorted { ($0.day, $0.stamp, $0.puzzle) < ($1.day, $1.stamp, $1.puzzle) }
        let returned = try missed.filter { attempt in
            // Only a puzzle from your own game has a colon: `<record ID>:<half-move>`.
            try attempt.puzzle.contains(":") ? yours.contains(attempt.puzzle) : source.contains(attempt.puzzle)
        }
        return returned.map { DuePuzzle(puzzle: $0.puzzle, since: $0.day.adding(wait)) }
            + own.filter { latest[$0] == nil }.map { DuePuzzle(puzzle: $0, since: nil) }
    }
}
