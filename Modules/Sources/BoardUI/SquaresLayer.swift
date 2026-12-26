import ChessCore
import SwiftUI

/// The sixty-four leather squares. It changes only when the board is turned or the appearance does.
struct SquaresLayer: View {
    let geometry: BoardGeometry
    let palette: BoardPalette
    let showsCoordinates: Bool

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
                    .opacity(0.6)
            }
            if showsCoordinates { coordinates }
        }
        .frame(width: geometry.side, height: geometry.side)
        .compositingGroup()
    }

    /// Rank numbers at the top left of the left column, file letters at the bottom right of the bottom row.
    private var coordinates: some View {
        let size = geometry.squareSize * 0.2
        return ForEach(0..<8, id: \.self) { index in
            let left = geometry.square(column: 0, row: index), bottom = geometry.square(column: index, row: 7)
            Text(verbatim: String(left.rank + 1))
                .foregroundStyle(palette.ink(onDark: left.isDark))
                .frame(width: geometry.squareSize - 6, height: geometry.squareSize - 4, alignment: .topLeading)
                .position(geometry.center(of: left))
            Text(verbatim: String(bottom.name.prefix(1)))
                .foregroundStyle(palette.ink(onDark: bottom.isDark))
                .frame(width: geometry.squareSize - 6, height: geometry.squareSize - 2, alignment: .bottomTrailing)
                .position(geometry.center(of: bottom))
        }
        .font(.custom("Futura-Medium", fixedSize: size))
        .opacity(palette.highContrast ? 1 : 0.75)
    }
}
