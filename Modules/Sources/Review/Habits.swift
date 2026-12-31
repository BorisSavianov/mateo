/// A kind of mistake that can come back.
public enum Habit: Hashable, Sendable {
    /// Material given away, by the pattern that took it where the board proves one.
    case loses(Reason.Pattern?)
    /// Material that could have been won.
    case misses(Reason.Pattern?)
    case allowsMate, missesMate

    /// Nil for the reason of a good move.
    init?(_ reason: Reason) {
        switch reason.claim {
        case .loses: self = .loses(reason.pattern)
        case .misses: self = .misses(reason.pattern)
        case .allowsMate: self = .allowsMate
        case .missesMate: self = .missesMate
        case .forcesMate, .avoidsMate, .wins, .saves: return nil
        }
    }
}

/// The mistakes that come back, from the slips of one player in several games.
public struct Habits: Sendable, Hashable {
    /// A slip: the game and its half-move, counted from 1.
    public struct Moment: Sendable, Hashable {
        public let game: String
        public let halfMove: Int

        public init(game: String, halfMove: Int) {
            self.game = game
            self.halfMove = halfMove
        }
    }

    public struct Group: Sendable, Hashable {
        public let habit: Habit
        /// In the order they were given.
        public let moments: [Moment]
    }

    /// The most frequent first, four at most, each met twice or more.
    public let groups: [Group]
    /// Slips the board proves no reason for.
    public let unexplained: Int
    public let games: Int

    public init(_ slips: [(moment: Moment, reason: Reason?)], games: Int) {
        var order: [Habit] = [], met: [Habit: [Moment]] = [:], unexplained = 0
        for (moment, reason) in slips {
            guard let habit = reason.flatMap({ Habit($0) }) else {
                unexplained += 1
                continue
            }
            if met[habit] == nil { order.append(habit) }
            met[habit, default: []].append(moment)
        }
        let repeated = order.map { Group(habit: $0, moments: met[$0]!) }.filter { $0.moments.count > 1 }
        // Sorting keeps those that came as often in the order they were first met.
        groups = Array(repeated.enumerated().sorted {
            ($0.element.moments.count, $1.offset) > ($1.element.moments.count, $0.offset)
        }.map(\.element).prefix(4))
        self.unexplained = unexplained
        self.games = games
    }
}
