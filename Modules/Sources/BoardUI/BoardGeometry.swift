import ChessCore
import CoreGraphics

/// Where each square is on a board of a given size, seen from either side.
public struct BoardGeometry: Equatable, Sendable {
    public let side: CGFloat
    public let flipped: Bool

    public init(side: CGFloat, flipped: Bool) {
        self.side = side
        self.flipped = flipped
    }

    public var squareSize: CGFloat { side / 8 }

    /// Column and row as seen: (0, 0) is the top left corner.
    public func place(of square: Square) -> (column: Int, row: Int) {
        flipped ? (7 - square.file, square.rank) : (square.file, 7 - square.rank)
    }

    public func square(column: Int, row: Int) -> Square {
        flipped ? Square(file: 7 - column, rank: row) : Square(file: column, rank: 7 - row)
    }

    public func frame(of square: Square) -> CGRect {
        let (column, row) = place(of: square)
        return CGRect(x: CGFloat(column) * squareSize, y: CGFloat(row) * squareSize, width: squareSize, height: squareSize)
    }

    public func center(of square: Square) -> CGPoint {
        let frame = frame(of: square)
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    public func square(at point: CGPoint) -> Square? {
        guard side > 0, point.x >= 0, point.y >= 0, point.x < side, point.y < side else { return nil }
        return square(column: min(Int(point.x / squareSize), 7), row: min(Int(point.y / squareSize), 7))
    }
}
