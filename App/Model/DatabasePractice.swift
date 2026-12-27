import Foundation
import Storage
import Training

/// Placeholder until the parts of milestones 6 and 10 that write and read day records are merged. Never commit this.
actor DatabasePractice: PracticeStore {
    private var kept = Practice()
    init(database: GameDatabase) {}
    func practice() -> Practice { kept }
    func add(_ note: AttemptNote) {
        kept.attempts.append(Attempt(puzzle: note.card.id, rating: note.card.rating, deviation: note.card.deviation, solved: note.solved, wrong: note.wrong,
                                     milliseconds: note.milliseconds, kind: note.card.kind, stamp: Stamp(kept.attempts.count, "a"), day: LocalDay(Date(), in: .current)))
    }
    func chooseStart(_ rating: Int) { kept.starts.append(ChosenStart(rating: rating, stamp: Stamp(0, "a"))) }
}
