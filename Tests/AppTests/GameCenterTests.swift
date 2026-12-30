import Testing
@testable import MateoTest

@MainActor @Suite struct GameCenterTests {
    @Test func aRatingWaitsForTheSignInAndIsSentOnce() {
        var sent: [Int] = []
        let center = GameCenter { sent.append($0) }
        center.rated(1230)
        #expect(sent.isEmpty && !center.isSignedIn)
        center.signedIn(true)
        center.rated(1230)
        center.rated(1250)
        #expect(sent == [1230, 1250] && center.isSignedIn)
    }

    @Test func anotherPlayerSigningInIsSentTheRatingAgain() {
        var sent: [Int] = []
        let center = GameCenter { sent.append($0) }
        center.signedIn(true)
        center.rated(1100)
        center.signedIn(false)
        center.signedIn(true)
        #expect(sent == [1100, 1100])
    }
}
