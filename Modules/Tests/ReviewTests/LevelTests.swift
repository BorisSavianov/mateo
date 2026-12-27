import Testing
@testable import Review

/// The rating Maia-3 is given, on Lichess's scale for blitz (data reference, section 3).
@Suite struct LevelTests {
    @Test(arguments: [(800, 1080), (1000, 1230), (1800, 1880), (900, 1155), (1350, 1500), (400, 780), (2200, 2227), (100, 600), (9000, 2600)])
    func readsAChessComRapidRatingFromTheTable(rating: Int, level: Int) {
        #expect(Level.chessCom(rating, blitz: false) == level)
    }

    @Test func readsTheOtherColumns() {
        #expect(Level.chessCom(710, blitz: true) == 1230)
        #expect(Level.chessCom(1295, blitz: true) == 1620)
        #expect(Level.lichess(1430, blitz: false) == 1230)
        #expect(Level.lichess(2015, blitz: false) == 1880)
        // Maia-3 learned from Lichess's blitz games, so those ratings are used as they are.
        #expect(Level.lichess(1500, blitz: true) == 1500)
        #expect(Level.lichess(3000, blitz: true) == 2600)
    }

    @Test func callsAGameBlitzByTheTimeItIsLikelyToTake() {
        #expect(Level.isBlitz(clock: "180+2", on: .chessCom))
        #expect(Level.isBlitz(clock: "599", on: .chessCom))
        #expect(!Level.isBlitz(clock: "600", on: .chessCom))
        #expect(Level.isBlitz(clock: "300+5", on: .chessCom))
        #expect(!Level.isBlitz(clock: "300+5", on: .lichess))
        #expect(!Level.isBlitz(clock: "480", on: .lichess))
        for longer in [nil, "-", "?", "1/86400", "40/9000"] {
            #expect(!Level.isBlitz(clock: longer, on: .chessCom))
        }
    }
}
