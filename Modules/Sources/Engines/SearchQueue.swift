/// Who searches next. Your game comes before any review.
public enum SearchPriority: Int, Sendable, Comparable {
    case background, game

    public static func < (a: SearchPriority, b: SearchPriority) -> Bool { a.rawValue < b.rawValue }
}

/// The waiting searches: the most urgent first, and among equals the one that has waited longest.
struct SearchQueue<Job> {
    private var waiting: [(job: Job, priority: SearchPriority)] = []

    mutating func add(_ job: Job, priority: SearchPriority) {
        let index = waiting.firstIndex { $0.priority < priority } ?? waiting.endIndex
        waiting.insert((job, priority), at: index)
    }

    mutating func next() -> Job? {
        waiting.isEmpty ? nil : waiting.removeFirst().job
    }
}
