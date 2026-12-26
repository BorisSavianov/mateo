#if MATEO_TEST
import BoardUI
import SwiftUI

/// Turn the board, copy the position, start again.
struct ActionBar: View {
    let model: BoardModel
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
        #if os(iOS)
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
#endif
