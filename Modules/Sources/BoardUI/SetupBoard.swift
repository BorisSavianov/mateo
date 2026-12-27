import ChessCore
import SwiftUI

/// A board for setting up a position: any pieces anywhere, and a press says where.
public struct SetupBoard: View {
    private let pieces: [Square: Piece]
    private let flipped: Bool
    private let marked: Set<Square>
    private let press: (Square) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.boardHighContrast) private var highContrast

    public init(pieces: [Square: Piece], flipped: Bool = false, marked: Set<Square> = [], press: @escaping (Square) -> Void) {
        self.pieces = pieces
        self.flipped = flipped
        self.marked = marked
        self.press = press
    }

    public var body: some View {
        GeometryReader { proxy in
            let geometry = BoardGeometry(side: min(proxy.size.width, proxy.size.height), flipped: flipped)
            let palette = BoardPalette(scheme: scheme, contrast: highContrast ? .increased : contrast)
            ZStack {
                SquaresLayer(geometry: geometry, palette: palette)
                CoordinatesLayer(geometry: geometry, palette: palette, marks: [:])
                // In reading order, as VoiceOver meets them.
                ForEach((0..<64).map { geometry.square(column: $0 % 8, row: $0 / 8) }, id: \.self) { square in
                    cell(square, size: geometry.squareSize, outlined: palette.highContrast)
                        .position(geometry.center(of: square))
                }
            }
            .frame(width: geometry.side, height: geometry.side)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Chess board", bundle: #bundle))
    }

    private func cell(_ square: Square, size: CGFloat, outlined: Bool) -> some View {
        Button { press(square) } label: {
            ZStack {
                if let piece = pieces[square] {
                    PieceArt.image(piece, outlined: outlined)
                        .resizable()
                        .frame(width: size * PieceArt.scale, height: size * PieceArt.scale)
                        .allowsHitTesting(false) // the art is larger than its square
                }
            }
            .frame(width: size, height: size)
            .overlay {
                if marked.contains(square) {
                    // Light within dark, so that it shows on either square.
                    Rectangle().strokeBorder(.black, lineWidth: 4)
                    Rectangle().strokeBorder(Color(hex: 0xEDB650), lineWidth: 3)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: BoardWording.square(square, pieces[square])))
        .accessibilityValue(marked.contains(square) ? Text("Worth a second look", bundle: #bundle) : Text(verbatim: ""))
        .accessibilityInputLabels([Text(verbatim: square.name)])
        .accessibilityIdentifier("square-\(square.name)")
    }
}
