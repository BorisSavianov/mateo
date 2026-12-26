import ChessCore
import SwiftUI

/// What the board says about the position: last move, chosen piece, where it may go, check.
struct MarksLayer: View {
    let geometry: BoardGeometry
    let palette: BoardPalette
    let lastMove: Move?
    let selected: Square?
    /// Legal destinations, and whether each one takes a piece.
    let targets: [Square: Bool]
    let hover: Square?
    let checked: Square?
    let cursor: Square?
    var hint: BoardController.Hint?
    var differentiate = false

    var body: some View {
        let size = geometry.squareSize
        ZStack {
            if let lastMove {
                ForEach([lastMove.from, lastMove.to], id: \.self) { square in
                    Rectangle().fill(palette.fill(.lastMove))
                        .overlay {
                            if differentiate {
                                // A shape of its own: a broken line round both squares.
                                Rectangle().strokeBorder(palette.edge, style: StrokeStyle(lineWidth: max(2, size * 0.06), dash: [size * 0.16, size * 0.1]))
                            } else {
                                Rectangle().strokeBorder(palette.brass, lineWidth: square == lastMove.from ? size * 0.05 : 0)
                            }
                        }
                        .placed(on: square, geometry)
                }
            }
            if let selected {
                Rectangle().fill(palette.fill(.selected))
                    .overlay { if differentiate { Rectangle().strokeBorder(palette.edge, lineWidth: max(2, size * 0.06)) } }
                    .placed(on: selected, geometry)
            }
            if let checked {
                Rectangle().fill(palette.fill(.check))
                    .overlay { Rectangle().strokeBorder(palette.checkLine, lineWidth: max(1.5, size * 0.025)).padding(size * 0.07) }
                    .placed(on: checked, geometry)
            }
            ForEach(targets.sorted { $0.key.index < $1.key.index }, id: \.key) { square, captures in
                Group {
                    if captures {
                        captureFrame(size: size)
                    } else {
                        diamond(size: size)
                    }
                }
                .placed(on: square, geometry)
            }
            if let hint {
                // The same frame that marks a piece you can take: here is something to press.
                captureFrame(size: size).placed(on: hint.from, geometry)
                if let to = hint.to { captureFrame(size: size).placed(on: to, geometry) }
            }
            if let hover, targets[hover] != nil {
                Rectangle().fill(palette.brass.opacity(0.55))
                    .overlay { Rectangle().strokeBorder(palette.edge, lineWidth: 1.5) }
                    .placed(on: hover, geometry)
            }
            if let cursor {
                RoundedRectangle(cornerRadius: size * 0.08).strokeBorder(palette.edge, lineWidth: 5)
                    .overlay { RoundedRectangle(cornerRadius: size * 0.08).strokeBorder(.white, lineWidth: 2).padding(1.5) }
                    .placed(on: cursor, geometry)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
    }

    private func diamond(size: CGFloat) -> some View {
        Rectangle()
            .fill(palette.brass)
            .strokeBorder(palette.edge, lineWidth: max(1.5, size * 0.03))
            .frame(width: size * 0.22, height: size * 0.22)
            .rotationEffect(.degrees(45))
    }

    private func captureFrame(size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.1)
        return shape.fill(.white.opacity(0.18))
            .overlay { shape.strokeBorder(palette.edge, lineWidth: size * 0.09) }
            .overlay { shape.strokeBorder(palette.brass, lineWidth: size * 0.055).padding(size * 0.018) }
            .padding(size * 0.03)
    }
}

/// A brass arrow over the pieces, from the middle of one square to the edge of the other's middle.
struct HintArrow: View {
    let from: Square
    let to: Square
    let geometry: BoardGeometry
    let palette: BoardPalette

    var body: some View {
        let arrow = path
        arrow.fill(palette.brass).stroke(palette.edge, style: StrokeStyle(lineWidth: max(1.5, geometry.squareSize * 0.03), lineJoin: .round))
            .shadow(color: .black.opacity(0.35), radius: geometry.squareSize * 0.05, y: geometry.squareSize * 0.03)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var path: Path {
        let size = geometry.squareSize, start = geometry.center(of: from), end = geometry.center(of: to)
        let length = hypot(end.x - start.x, end.y - start.y), half = size * 0.05, head = size * 0.17, tip = length - size * 0.12
        var path = Path()
        path.addLines([CGPoint(x: size * 0.3, y: -half), CGPoint(x: tip - head * 1.5, y: -half), CGPoint(x: tip - head * 1.5, y: -head),
                       CGPoint(x: tip, y: 0), CGPoint(x: tip - head * 1.5, y: head), CGPoint(x: tip - head * 1.5, y: half),
                       CGPoint(x: size * 0.3, y: half)])
        path.closeSubpath()
        return path.applying(CGAffineTransform(translationX: start.x, y: start.y).rotated(by: atan2(end.y - start.y, end.x - start.x)))
    }
}

extension View {
    /// Sizes a mark to one square and puts it there.
    func placed(on square: Square, _ geometry: BoardGeometry) -> some View {
        frame(width: geometry.squareSize, height: geometry.squareSize).position(geometry.center(of: square))
    }
}
