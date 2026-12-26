import Testing
@testable import Engines

/// Your game comes first: a hint or the computer's move never waits behind a review.
@Suite struct SearchQueueTests {
    @Test func aGameSearchGoesBeforeWaitingReviewSearches() {
        var queue = SearchQueue<String>()
        queue.add("review 1", priority: .background)
        queue.add("review 2", priority: .background)
        queue.add("hint", priority: .game)
        queue.add("reply", priority: .game)
        #expect([queue.next(), queue.next(), queue.next(), queue.next(), queue.next()] == ["hint", "reply", "review 1", "review 2", nil])
    }
}
