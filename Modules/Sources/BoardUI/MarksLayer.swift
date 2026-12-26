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

extension View {
    /// Sizes a mark to one square and puts it there.
    func placed(on square: Square, _ geometry: BoardGeometry) -> some View {
        frame(width: geometry.squareSize, height: geometry.squareSize).position(geometry.center(of: square))
    }
}
