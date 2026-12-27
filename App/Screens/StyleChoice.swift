import BoardUI
import ChessCore
import Engines
import SwiftUI

/// The four styles as four squares of the board, the chosen one solid.
struct StyleChoice: View {
    @Binding var style: Style
    var isShort = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.boardHighContrast) private var highContrast

    private static let pieces: [Style: PieceKind] = [.natural: .pawn, .aggressive: .queen, .solid: .rook, .tricky: .knight]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Style").font(.subheadline).foregroundStyle(.soft)
            if typeSize.isAccessibilitySize {
                VStack(spacing: Space.s) { ForEach(Style.allCases, id: \.self) { row($0) } }
            } else {
                HStack(alignment: .top, spacing: Space.xs) { ForEach(Array(Style.allCases.enumerated()), id: \.element) { square($1, $0) } }
            }
            Text(verbatim: GameWording.detail(style))
                .font(.callout)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("style-detail")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Style"))
    }

    private var palette: BoardPalette { BoardPalette(scheme: scheme, contrast: highContrast ? .increased : contrast) }

    private func square(_ option: Style, _ index: Int) -> some View {
        let chosen = option == style
        return Button { style = option } label: {
            VStack(spacing: Space.xs) {
                Rectangle().fill(chosen ? AnyShapeStyle(Tone.hot) : AnyShapeStyle(index.isMultiple(of: 2) ? palette.light : palette.dark))
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxHeight: isShort ? 56 : 96)
                    // In high contrast a white square is the colour of the page, so it gets an edge.
                    .overlay { if contrast == .increased || highContrast { Rectangle().strokeBorder(.ink, lineWidth: Stroke.hair).aspectRatio(1, contentMode: .fit) } }
                    .overlay { PieceImage(Piece(side: .white, kind: Self.pieces[option]!)).allowsHitTesting(false) }
                Text(verbatim: GameWording.name(option))
                    .voice(.action)
                    .foregroundStyle(chosen ? .hot : .soft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: GameWording.name(option)))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// At the largest text sizes the names need the whole width.
    private func row(_ option: Style) -> some View {
        let chosen = option == style
        return Button { style = option } label: {
            Text(verbatim: GameWording.name(option))
                .voice(.action)
                .foregroundStyle(chosen ? .paper : .ink)
                .frame(maxWidth: .infinity, minHeight: Target.least)
                .background(chosen ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
                .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.hair) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
