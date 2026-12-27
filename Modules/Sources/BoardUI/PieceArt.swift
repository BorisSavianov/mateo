import ChessCore
import SwiftUI

/// One piece, filling the square it is given. It is drawn, not loaded, so it is sharp at any size.
struct PieceGlyph: View, Equatable {
    let piece: Piece
    let colours: PieceColours

    init(_ piece: Piece, palette: BoardPalette) {
        self.piece = piece
        colours = PieceColours(piece.side == .white ? .white : .black, scheme: palette.scheme, contrast: palette.contrast)
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            let figure = PieceShapes.figure(piece.kind)
            let edge = GraphicsContext.Shading.color(Color(hex: colours.edge))
            // All the edges first, then all the bodies, so that where parts meet there is no seam.
            for part in figure.body {
                context.stroke(part, with: edge, style: StrokeStyle(lineWidth: colours.edgeWidth * 2, lineJoin: .round))
            }
            for part in figure.body { context.fill(part, with: .color(Color(hex: colours.body))) }
            let detail = GraphicsContext.Shading.color(Color(hex: colours.detail))
            for cut in figure.cuts { context.stroke(cut, with: detail, style: StrokeStyle(lineWidth: 4.5, lineCap: .round)) }
            for dot in figure.dots { context.fill(dot, with: detail) }
        }
    }
}

/// The shape of a piece without its colours, for the hard offset under one in the air.
struct PieceSilhouette: View {
    let kind: PieceKind

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            for part in PieceShapes.figure(kind).body { context.fill(part, with: .color(.black)) }
        }
        .opacity(0.28)
    }
}

/// One piece as a flat shape in the colour of the words around it, for the pieces taken. Whose they
/// were is said by the band they stand in, and a small two-coloured piece turns hollow on a dark page.
public struct PieceMark: View {
    private let kind: PieceKind

    public init(_ kind: PieceKind) { self.kind = kind }

    public var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            for part in PieceShapes.figure(kind).body { context.fill(part, with: .foreground) }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// One piece, for places off the board.
public struct PieceImage: View {
    private let piece: Piece
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.boardHighContrast) private var highContrast

    public init(_ piece: Piece) { self.piece = piece }

    public var body: some View {
        PieceGlyph(piece, palette: BoardPalette(scheme: scheme, contrast: highContrast ? .increased : contrast))
            .equatable()
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}
