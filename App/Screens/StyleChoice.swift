import BoardUI
import ChessCore
import Engines
import SwiftUI

/// The four styles as four squares of the board, with a brass frame around the chosen one.
struct StyleChoice: View {
    @Binding var style: Style
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.boardHighContrast) private var highContrast

    private static let pieces: [Style: PieceKind] = [.natural: .pawn, .aggressive: .queen, .solid: .rook, .tricky: .knight]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Style").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
            if typeSize.isAccessibilitySize {
                VStack(spacing: 8) { ForEach(Style.allCases, id: \.self) { row($0) } }
            } else {
                HStack(alignment: .top, spacing: 0) { ForEach(Array(Style.allCases.enumerated()), id: \.element) { square($1, $0) } }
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
        let chosen = option == style, last = Style.allCases.count - 1
        return Button { style = option } label: {
            VStack(spacing: 6) {
                Rectangle().fill(index.isMultiple(of: 2) ? palette.light : palette.dark)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxHeight: 96)
                    .overlay { PieceImage(Piece(side: .white, kind: Self.pieces[option]!)).scaleEffect(1.25).allowsHitTesting(false) }
                    .overlay {
                        if chosen {
                            Rectangle().strokeBorder(Color(hex: 0xEDB650), lineWidth: 4)
                                .overlay { Rectangle().strokeBorder(Color(hex: 0x3A1A28), lineWidth: 1.5).padding(4) }
                        }
                    }
                    .clipShape(.rect(topLeadingRadius: index == 0 ? 14 : 0, bottomLeadingRadius: index == 0 ? 14 : 0,
                                     bottomTrailingRadius: index == last ? 14 : 0, topTrailingRadius: index == last ? 14 : 0))
                Text(verbatim: GameWording.name(option))
                    .font(.subheadline.weight(chosen ? .semibold : .regular))
                    .foregroundStyle(chosen ? Theme.text(scheme) : Theme.secondary(scheme))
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
                .foregroundStyle(chosen ? Theme.chosenText(scheme) : Theme.text(scheme))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(chosen ? Theme.chosen(scheme) : Theme.pill(scheme), in: .rect(cornerRadius: 12))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
