import Foundation
import Observation
import Storage
import Training

/// What the Progress screen shows, worked out from the stored attempts and games each time you open it.
@MainActor
@Observable
final class ProgressModel {
    struct Shown: Sendable {
        let figures: ProgressFigures
        let month: PracticeMonth
        let today: LocalDay
        var isEmpty: Bool { figures.puzzleRating == nil && figures.practised.isEmpty && figures.strength.games == 0 }
    }

    private(set) var shown: Shown?
    private(set) var failed = false
    @ObservationIgnored private let database: GameDatabase
    @ObservationIgnored private let patterns: PuzzlePatterns?
    @ObservationIgnored private let today: @Sendable () -> LocalDay

    init(database: GameDatabase, patterns: PuzzlePatterns?, today: @escaping @Sendable () -> LocalDay = { LocalDay(Date(), in: .current) }) {
        self.database = database
        self.patterns = patterns
        self.today = today
    }

    func refresh() async {
        do {
            let rows = try await database.progressRows()
            shown = await Self.work(rows, patterns, today())
            failed = false
        } catch {
            failed = true
        }
    }

    @concurrent private static func work(_ rows: ProgressRows, _ patterns: PuzzlePatterns?, _ today: LocalDay) async -> Shown {
        let names = (try? patterns?.patterns(of: Array(Set(rows.attempts.map(\.puzzle))))) ?? [:]
        let figures = ProgressFigures(rows, patterns: names)
        return Shown(figures: figures, month: figures.practice(inMonthOf: today), today: today)
    }
}
