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
}
