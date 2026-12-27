import CoreGraphics
import Testing
@testable import MateoTest

/// The marks on the advantage graph: a slip and the move that punishes it are neighbours, and both must be seen.
@MainActor @Suite struct GraphPinTests {
    private let size: CGFloat = 24

    @Test func marksWithRoomStandOnTheCurve() {
        let points = [CGPoint(x: 40, y: 80), CGPoint(x: 200, y: 20)]
        #expect(AdvantageGraph.places(points, size: size, height: 120) == points)
    }

    @Test(arguments: [CGFloat(10), 60, 110]) func neighboursDoNotCoverEachOther(y: CGFloat) {
        let places = AdvantageGraph.places([CGPoint(x: 100, y: y), CGPoint(x: 108, y: y), CGPoint(x: 116, y: y)], size: size, height: 120)
        for (first, second) in [(0, 1), (1, 2), (0, 2)] {
            #expect(hypot(places[first].x - places[second].x, places[first].y - places[second].y) >= size * 0.85)
        }
        for place in places { #expect((0...120).contains(place.y), "\(place.y) is off the graph") }
        #expect(places.map(\.x) == [100, 108, 116], "a mark never moves along the game")
    }

    /// The score stands over the place you are at, and no mark stands under it.
    @Test(arguments: [CGFloat(2), 12, 22]) func marksStandClearOfTheScore(y: CGFloat) {
        let score = CGRect(x: 90, y: -8, width: 44, height: 22)
        let places = AdvantageGraph.places([CGPoint(x: 100, y: y), CGPoint(x: 128, y: y)], size: size, height: 44, avoid: score)
        for place in places {
            let mark = CGRect(x: place.x - size / 2, y: place.y - size / 2, width: size, height: size)
            #expect(!mark.intersects(score), "the mark at \(place) is under the score")
        }
        #expect(places.map(\.x) == [100, 128], "a mark never moves along the game")
    }
}
