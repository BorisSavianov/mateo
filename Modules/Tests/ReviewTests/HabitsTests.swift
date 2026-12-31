import ChessCore
import Testing

@testable import Review

/// The mistakes that come back.
@Suite struct HabitsTests {
    private static func reason(_ claim: Reason.Claim, _ pattern: Reason.Pattern? = nil) -> Reason {
        Reason(claim: claim, pattern: pattern, position: .start, line: Reason.Line(moves: [], counted: 0, balance: 0), other: nil, marks: [])
    }

    private static func slips(_ reasons: [Reason?]) -> [(moment: Habits.Moment, reason: Reason?)] {
        reasons.enumerated().map { (Habits.Moment(game: "g", halfMove: $0.offset + 1), $0.element) }
    }

    private let fork = reason(.loses(Reason.Material()), .fork)
    private let missedFork = reason(.misses(Reason.Material()), .fork)
    private let mated = reason(.allowsMate(2))

    @Test func theMostOftenComeFirstAndOneOfAKindIsNoHabit() {
        let habits = Habits(Self.slips([mated, fork, missedFork, fork, mated, fork, nil, Self.reason(.wins(Reason.Material()))]), games: 3)
        #expect(habits.groups.map(\.habit) == [.loses(.fork), .allowsMate])
        #expect(habits.groups[0].moments.map(\.halfMove) == [2, 4, 6] && habits.groups[1].moments.map(\.halfMove) == [1, 5])
        #expect(habits.unexplained == 2 && habits.games == 3)
    }

    /// Of two that came as often, the one seen first, which is the latest, comes first. Four are shown at most.
    @Test func fourAtMost() {
        let kinds = [Self.reason(.missesMate(1)), mated, fork, missedFork, Self.reason(.loses(Reason.Material()))]
        let habits = Habits(Self.slips(kinds + kinds), games: 1)
        #expect(habits.groups.map(\.habit) == [.missesMate, .allowsMate, .loses(.fork), .misses(.fork)])
        #expect(habits.unexplained == 0)
    }

    @Test func nothingFromNothing() {
        let habits = Habits([], games: 0)
        #expect(habits.groups.isEmpty && habits.unexplained == 0 && habits.games == 0)
    }
}
