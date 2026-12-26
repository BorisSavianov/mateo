import BoardUI
import SwiftUI

/// Turn the board, copy the position, start again.
struct ActionBar: View {
    let model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 8) { buttons }
            } else if typeSize > .large {
                // Larger words don't fit four in a row on a phone, so they stand two by two.
                pairs
            } else {
                // So they do beside the board on a closed iPhone Duo held sideways, where the column is narrow.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { buttons.frame(minWidth: 60, idealWidth: 60, maxWidth: .infinity) }
                    pairs
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private var pairs: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 2), spacing: 6) { buttons }
    }

    @ViewBuilder private var buttons: some View {
        action("Turn board", "arrow.up.arrow.down", id: "turn-board") { model.board.turn() }
        action(model.justCopied ? "Copied" : "Copy position", "doc.on.doc", id: "copy-position") { model.copyPosition() }
        action("Start again", "arrow.counterclockwise", id: "start-again") { model.startAgain() }
        #if MATEO_TEST && os(iOS)
        TestMenu(model: model)
        #endif
    }

    private func action(_ title: LocalizedStringKey, _ symbol: String, id: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            ActionLabel(title: title, symbol: symbol)
        }
        .buttonStyle(ActionStyle())
        .accessibilityIdentifier(id)
    }
}

struct ActionLabel: View {
    let title: LocalizedStringKey
    let symbol: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight
    /// Side by side, one height for every symbol, so the words under them line up. Stacked, as at the largest
    /// sizes, each takes the height it needs.
    @ScaledMetric(relativeTo: .body) private var symbolHeight = 22

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).imageScale(.large).frame(height: typeSize.isAccessibilitySize ? nil : symbolHeight).accessibilityHidden(true)
            Text(title)
                .font(.custom(Lettering.face(weight), size: 15, relativeTo: .subheadline))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true) // a second line rather than "Turn b…"
        }
    }
}

/// Bare words on the iPhone, a mulberry pill on the Mac.
struct ActionStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.text(scheme))
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            #if os(macOS)
            .background(Theme.pill(scheme), in: .rect(cornerRadius: 16))
            #endif
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
