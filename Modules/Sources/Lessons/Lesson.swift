public struct Lesson: Sendable, Hashable, Identifiable {
    public enum Part: Sendable, Hashable { case middlegame, endgame }

    public let id: String
    public let part: Part
    public let title: String
    /// Paragraphs.
    public let idea: [String]
    public let positions: [LessonPosition]
    /// A puzzle theme.
    public let practice: String?

    public init(id: String, part: Part, title: String, idea: [String], positions: [LessonPosition], practice: String? = nil) {
        self.id = id
        self.part = part
        self.title = title
        self.idea = idea
        self.positions = positions
        self.practice = practice
    }
}

public struct LessonPosition: Sendable, Hashable {
    public enum Goal: Sendable, Hashable {
        case queen
        case hold(moves: Int)
    }

    public enum Task: Sendable, Hashable {
        /// The moves that answer it, in UCI notation, and why.
        case find(answers: [String], why: String)
        case playOut(Goal)
    }

    public let fen: String
    public let prompt: String
    public let task: Task
    /// The `Fact.Kind` raw values the position teaches.
    public let shows: [String]

    public init(fen: String, prompt: String, task: Task, shows: [String] = []) {
        self.fen = fen
        self.prompt = prompt
        self.task = task
        self.shows = shows
    }
}
