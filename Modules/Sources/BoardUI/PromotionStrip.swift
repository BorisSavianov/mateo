import ChessCore
import SwiftUI

/// Four pieces over the file where the pawn arrives, the queen nearest to it.
struct PromotionStrip: View {
    let geometry: BoardGeometry
    let palette: BoardPalette
    let promotion: BoardController.Promotion
    let side: Side
    let choose: (PieceKind) -> Void

    private static let choices: [PieceKind] = [.queen, .knight, .rook, .bishop]

    var body: some View {
        let size = geometry.squareSize
        let (column, row) = geometry.place(of: promotion.to)
        let down = row < 4
        VStack(spacing: 0) {
            ForEach(down ? Self.choices : Self.choices.reversed(), id: \.self) { kind in
                Button { choose(kind) } label: {
                    PieceGlyph(Piece(side: side, kind: kind), palette: palette)
                        .frame(width: size, height: size)
                        .background(kind == .queen ? palette.color(.hot) : palette.color(.paper))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Promote to \(BoardWording.name(kind))", bundle: #bundle))
                .accessibilityIdentifier("promote-\(BoardWording.name(kind))")
            }
        }
        .border(palette.color(.ink), width: Stroke.block)
        .position(x: (CGFloat(column) + 0.5) * size, y: down ? size * 2 : geometry.side - size * 2)
        .frame(width: geometry.side, height: geometry.side)
        .accessibilityAddTraits(.isModal)
    }
}
