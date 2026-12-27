import Engines
import Storage
import Training

/// Joins the three modules, which may not import each other. The modules' ProgressTests use this same file.
extension StrengthEstimate {
    init(_ rows: StrengthRows) { self.init(games: rows.games.map(CountedGame.init), entered: rows.entered.map(EnteredRating.init)) }
}

extension ProgressFigures {
    /// `patterns` gives the names of the patterns for each puzzle of the collection in `rows.attempts`.
    init(_ rows: ProgressRows, patterns: [String: Set<String>]) {
        self.init(attempts: Attempt.all(rows.attempts), starts: rows.starts.compactMap(ChosenStart.init), patterns: patterns,
                  games: rows.games.map(CountedGame.init), entered: rows.entered.map(EnteredRating.init))
    }
}

extension Attempt {
    static func all(_ rows: [AttemptRow]) -> [Attempt] {
        // Thousands of attempts share a few hundred dates, and reading a date is slow.
        var days: [String: LocalDay] = [:]
        return rows.compactMap { row in
            guard let kind = Kind(rawValue: row.how), let day = days[row.day] ?? LocalDay(row.day) else { return nil }
            days[row.day] = day
            return Attempt(puzzle: row.puzzle, rating: row.rating, deviation: row.deviation, solved: row.solved, wrong: row.wrong,
                           milliseconds: row.milliseconds, kind: kind, stamp: Training.Stamp(row.stamp), day: day)
        }
    }
}

extension CountedGame {
    init(_ row: CountedGameRow) {
        self.init(id: row.id, opponent: ComputerOpponent.baseLabel(ofSetting: row.setting, style: Style(rawValue: row.style) ?? .natural),
                  score: row.score, ended: row.ended)
    }
}

extension EnteredRating {
    init(_ row: RatingRow) { self.init(rating: row.rating, stamp: Training.Stamp(row.stamp)) }
}

extension ChosenStart {
    init?(_ row: RatingRow) {
        guard let rating = row.rating else { return nil }
        self.init(rating: rating, stamp: Training.Stamp(row.stamp))
    }
}

extension Training.Stamp {
    init(_ stamp: Storage.Stamp) { self.init(stamp.milliseconds, stamp.device) }
}
