import BoardUI
import SwiftUI

/// Turn the board, copy the position, start again.
struct ActionBar: View {
    let model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 6))
        layout {
            action("Turn board", "arrow.up.arrow.down", id: "turn-board") { model.board.turn() }
            action(model.justCopied ? "Copied" : "Copy position", "doc.on.doc", id: "copy-position") { model.copyPosition() }
            action("Start again", "arrow.counterclockwise", id: "start-again") { model.startAgain() }
            #if MATEO_TEST && os(iOS)
            TestMenu(model: model)
            #endif
        }
        .padding(.horizontal, 4)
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

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).imageScale(.large).frame(height: 22).accessibilityHidden(true)
            Text(title)
                .font(.custom("Futura-Medium", size: 15, relativeTo: .subheadline))
                .multilineTextAlignment(.center)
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
