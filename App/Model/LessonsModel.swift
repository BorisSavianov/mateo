import BoardUI
import Lessons
import Observation
import Storage

/// Where the number of positions solved in each lesson is kept.
protocol LessonStore: Sendable {
    func solved(_ ids: [String]) async throws -> [String: Int]
    func set(_ id: String, solved: Int) async throws
}

/// In the database's synced settings, one for each lesson.
struct DatabaseLessons: LessonStore {
    let database: GameDatabase

    func solved(_ ids: [String]) async throws -> [String: Int] {
        var solved: [String: Int] = [:]
        for id in ids { solved[id] = try await database.setting(Self.key(id))?.int }
        return solved
    }

    func set(_ id: String, solved: Int) async throws { try await database.set(Self.key(id), .int(solved)) }

    private static func key(_ id: String) -> String { "lesson-\(id)" }
}

/// The course, how far you are in it, and the lesson that is open.
@MainActor
@Observable
final class LessonsModel {
    let lessons: [Lesson]
    private(set) var solved: [String: Int] = [:]
    private(set) var session: LessonSession?
    private(set) var failed = false
    @ObservationIgnored private let store: any LessonStore
    @ObservationIgnored private let check: BetterMove.Check
    @ObservationIgnored var onLeft: (@MainActor () async -> Void)?
    @ObservationIgnored var hear: (@MainActor ([BoardSound]) -> Void)?

    init(_ lessons: [Lesson] = Course.lessons, store: any LessonStore, check: @escaping BetterMove.Check) {
        self.lessons = lessons
        self.store = store
        self.check = check
    }

    func refresh() async {
        if let kept = try? await store.solved(lessons.map(\.id)) { solved = kept }
    }

    func start(_ lesson: Lesson) { session = make(lesson) }

    /// The lesson at the first position not yet solved, or at its start once all are.
    func make(_ lesson: Lesson) -> LessonSession {
        let done = solved[lesson.id, default: 0]
        let session = LessonSession(lesson, from: done < lesson.positions.count ? done : 0, board: BoardController(), check: check) { [weak self] in
            await self?.keep(lesson.id, $0)
        }
        session.hear = hear
        return session
    }

    func leave() async {
        guard let session else { return }
        session.leave()
        await session.settled()
        // Another one may have been opened while this one was saving.
        if self.session === session { self.session = nil }
        await onLeft?()
    }

    private func keep(_ id: String, _ count: Int) async {
        // What's stored may not have been read yet: a lesson can be opened from a reading.
        if let kept = try? await store.solved([id])[id] { solved[id] = max(kept, solved[id, default: 0]) }
        guard count > solved[id, default: 0] else { return }
        solved[id] = count
        do { try await store.set(id, solved: count) } catch { failed = true }
    }
}
