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
    var beaten: Square?

    var body: some View {
        let size = geometry.squareSize
        ZStack {
            if let lastMove {
                ForEach([lastMove.from, lastMove.to], id: \.self) { square in
                    Rectangle().fill(palette.fill(.lastMove))
                        .overlay {
                            if differentiate {
                                // A shape of its own: a broken line round both squares.
                                Rectangle().strokeBorder(palette.black, style: StrokeStyle(lineWidth: max(2, size * 0.06), dash: [size * 0.16, size * 0.1]))
                            }
                        }
                        .placed(on: square, geometry)
                }
            }
            if let selected {
                Rectangle().fill(palette.fill(.selected))
                    .overlay { if differentiate { Rectangle().strokeBorder(palette.black, lineWidth: max(2, size * 0.06)) } }
                    .placed(on: selected, geometry)
            }
            if let checked {
                // Check is told by its colour, a frame and its own mark.
                Rectangle().fill(palette.fill(.check))
                    .overlay { Rectangle().strokeBorder(palette.color(.onHot), lineWidth: max(2, size * 0.04)).padding(size * 0.06) }
                    .overlay(alignment: .topTrailing) {
                        // A beaten king lies down, which says more than the sign would.
                        Text(verbatim: checked == beaten ? "" : "+").font(Voice.font(size: size * 0.38)).foregroundStyle(palette.color(.onHot))
                            .padding(.trailing, size * 0.13).padding(.top, size * 0.02)
                    }
                    .placed(on: checked, geometry)
            }
            ForEach(targets.sorted { $0.key.index < $1.key.index }, id: \.key) { square, captures in
                Group {
                    if captures {
                        captureMarks(size: size)
                    } else {
                        dot(size: size)
                    }
                }
                .placed(on: square, geometry)
            }
            if let hint {
                // The same corners that mark a piece you can take: here is something to press.
                captureMarks(size: size).placed(on: hint.from, geometry)
                if let to = hint.to { captureMarks(size: size).placed(on: to, geometry) }
            }
            if let hover, targets[hover] != nil {
                Rectangle().fill(palette.color(.hot).opacity(0.55))
                    .overlay { Rectangle().strokeBorder(palette.black, lineWidth: Stroke.block) }
                    .placed(on: hover, geometry)
            }
            if let cursor {
                Rectangle().strokeBorder(palette.black, lineWidth: 5)
                    .overlay { Rectangle().strokeBorder(palette.chalk, lineWidth: 2).padding(5) }
                    .placed(on: cursor, geometry)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
    }

    /// Where a piece may go: a small solid square.
    private func dot(size: CGFloat) -> some View {
        Rectangle()
            .fill(palette.black)
            .strokeBorder(palette.chalk, lineWidth: max(1, size * 0.03))
            .frame(width: size * 0.24, height: size * 0.24)
    }

    /// A piece that can be taken: four heavy corners, like crop marks.
    private func captureMarks(size: CGFloat) -> some View {
        Corners()
            .stroke(palette.chalk, style: StrokeStyle(lineWidth: size * 0.14, lineCap: .square))
            .overlay { Corners().stroke(palette.black, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .square)) }
            .padding(size * 0.07)
    }
}

private struct Corners: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let arm = rect.width * 0.26
        var path = Path()
        for (x, y, dx, dy) in [(rect.minX, rect.minY, 1.0, 1.0), (rect.maxX, rect.minY, -1.0, 1.0),
                               (rect.minX, rect.maxY, 1.0, -1.0), (rect.maxX, rect.maxY, -1.0, -1.0)] {
            path.move(to: CGPoint(x: x + arm * dx, y: y))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + arm * dy))
        }
        return path
    }
}

/// An arrow from the middle of one square to the edge of the other's middle: vermilion for a hint, ink for a move being explained.
struct HintArrow: View {
    let from: Square
    let to: Square
    let geometry: BoardGeometry
    let palette: BoardPalette

    /// How much of its length is there.
    var grown: CGFloat = 1
    /// A move being explained, rather than one to make.
    var note = false

    var body: some View {
        let arrow = ArrowShape(from: geometry.center(of: from), to: geometry.center(of: to), size: geometry.squareSize, grown: grown)
        arrow.fill(note ? palette.black : palette.color(.hot))
            .stroke(palette.chalk, style: StrokeStyle(lineWidth: max(1, geometry.squareSize * 0.028), lineJoin: .miter))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

}

/// Its head stops short of the middle of the square, so that the piece there stays readable.
private struct ArrowShape: Shape {
    let from: CGPoint
    let to: CGPoint
    let size: CGFloat
    var grown: CGFloat

    var animatableData: CGFloat {
        get { grown }
        set { grown = newValue }
    }

    nonisolated func path(in _: CGRect) -> Path {
        let start = from, end = to
        let length = max(hypot(end.x - start.x, end.y - start.y) * grown, size * 0.7), half = size * 0.065, head = size * 0.2, tip = length - size * 0.12
        var path = Path()
        path.addLines([CGPoint(x: size * 0.3, y: -half), CGPoint(x: tip - head * 1.5, y: -half), CGPoint(x: tip - head * 1.5, y: -head),
                       CGPoint(x: tip, y: 0), CGPoint(x: tip - head * 1.5, y: head), CGPoint(x: tip - head * 1.5, y: half),
                       CGPoint(x: size * 0.3, y: half)])
        path.closeSubpath()
        return path.applying(CGAffineTransform(translationX: start.x, y: start.y).rotated(by: atan2(end.y - start.y, end.x - start.x)))
    }
}

/// A move being explained. It lies under the pieces and grows from its start.
struct NoteArrow: View {
    let move: Move
    let geometry: BoardGeometry
    let palette: BoardPalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        HintArrow(from: move.from, to: move.to, geometry: geometry, palette: palette, grown: grown || reduceMotion ? 1 : 0, note: true)
            .onAppear { withAnimation(.easeOut(duration: Motion.arrow)) { grown = true } }
    }
}

/// The numbered tabs on the squares that sentences talk about. A pin sits on the other corner.
struct NumbersLayer: View {
    let numbers: [Square: Int]
    let geometry: BoardGeometry
    let palette: BoardPalette

    var body: some View {
        let size = geometry.squareSize * 0.34
        ZStack {
            ForEach(numbers.sorted { $0.value < $1.value }, id: \.key) { square, number in
                Text(verbatim: "\(number)")
                    .font(Voice.font(size: size * 0.88))
                    .foregroundStyle(palette.chalk)
                    .frame(width: size, height: size)
                    .background(palette.black)
                    .border(palette.chalk, width: max(1, size * 0.07))
                    .position(tab(on: square, size))
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .allowsHitTesting(false)
        .accessibilityHidden(true) // its square says the number
    }

    private func tab(on square: Square, _ size: CGFloat) -> CGPoint {
        let frame = geometry.frame(of: square)
        return CGPoint(x: frame.minX + size * 0.5, y: frame.minY + size * 0.5)
    }
}

extension View {
    /// Sizes a mark to one square and puts it there.
    func placed(on square: Square, _ geometry: BoardGeometry) -> some View {
        frame(width: geometry.squareSize, height: geometry.squareSize).position(geometry.center(of: square))
    }
}
