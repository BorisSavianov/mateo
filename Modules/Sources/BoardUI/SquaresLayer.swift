import ChessCore
import SwiftUI

/// The sixty-four leather squares. It changes only when the board is turned or the appearance does.
struct SquaresLayer: View {
    let geometry: BoardGeometry
    let palette: BoardPalette

    var body: some View {
        ZStack {
            Canvas { context, _ in
                for square in Square.all {
                    context.fill(Path(geometry.frame(of: square)), with: .color(square.isDark ? palette.dark : palette.light))
                }
            }
            if !palette.highContrast {
                Image(decorative: "grain", bundle: #bundle)
                    .resizable(resizingMode: .tile)
                    .blendMode(.softLight)
                    .opacity(0.45)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .compositingGroup()
    }
}

/// Rank numbers at the top left of the left column, file letters at the bottom right of the bottom row.
/// They lie above the marks, so their ink follows what is under them. They are drawn, not laid out as
/// words: VoiceOver already hears each square's name.
struct CoordinatesLayer: View {
    let geometry: BoardGeometry
    let palette: BoardPalette
    let marks: [Square: BoardPalette.Mark]
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        let face = Lettering.face(weight)
        return Canvas { context, _ in
            let font = Font.custom(face, fixedSize: geometry.squareSize * 0.2)
            func ink(_ square: Square) -> Color {
                marks[square].map { palette.ink(onDark: square.isDark, mark: $0) } ?? palette.ink(onDark: square.isDark)
            }
            for index in 0..<8 {
                let left = geometry.square(column: 0, row: index), bottom = geometry.square(column: index, row: 7)
                let top = geometry.frame(of: left), low = geometry.frame(of: bottom)
                context.draw(Text(verbatim: String(left.rank + 1)).font(font).foregroundStyle(ink(left)),
                             at: CGPoint(x: top.minX + 3, y: top.minY + 2), anchor: .topLeading)
                context.draw(Text(verbatim: String(bottom.name.prefix(1))).font(font).foregroundStyle(ink(bottom)),
                             at: CGPoint(x: low.maxX - 3, y: low.maxY - 1), anchor: .bottomTrailing)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
    }
}
