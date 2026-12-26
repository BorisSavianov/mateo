import BoardUI
import ChessCore
import CoreGraphics
import Testing

@Suite struct BoardGeometryTests {
    @Test func whiteSitsAtTheBottom() {
        let geometry = BoardGeometry(side: 400, flipped: false)
        #expect(geometry.squareSize == 50)
        #expect(geometry.frame(of: Square("a1")!) == CGRect(x: 0, y: 350, width: 50, height: 50))
        #expect(geometry.frame(of: Square("h8")!) == CGRect(x: 350, y: 0, width: 50, height: 50))
    }

    @Test func turnedBoard() {
        let geometry = BoardGeometry(side: 400, flipped: true)
        #expect(geometry.frame(of: Square("a1")!) == CGRect(x: 350, y: 0, width: 50, height: 50))
        #expect(geometry.frame(of: Square("h8")!) == CGRect(x: 0, y: 350, width: 50, height: 50))
    }

    @Test(arguments: [false, true]) func everyPointFindsItsSquare(flipped: Bool) {
        let geometry = BoardGeometry(side: 393, flipped: flipped)
        for square in Square.all {
            let frame = geometry.frame(of: square)
            #expect(geometry.square(at: CGPoint(x: frame.midX, y: frame.midY)) == square)
        }
    }

    @Test func outsideTheBoardIsNoSquare() {
        let geometry = BoardGeometry(side: 400, flipped: false)
        for point in [CGPoint(x: -1, y: 10), CGPoint(x: 10, y: -1), CGPoint(x: 400, y: 10), CGPoint(x: 10, y: 400)] {
            #expect(geometry.square(at: point) == nil)
        }
        #expect(BoardGeometry(side: 0, flipped: false).square(at: .zero) == nil)
    }
}
