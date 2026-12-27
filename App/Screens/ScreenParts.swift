import BoardUI
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// The top of a screen: a way back, the title in the middle, and at most one button after it.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var close: (() -> Void)?
    @ViewBuilder var trailing: Trailing
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        HStack(spacing: 8) {
            if let close {
                Button(action: close) { Image(systemName: Self.back).font(.title3).frame(minWidth: 44, minHeight: 44).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel(Text(Self.backName))
                    .accessibilityIdentifier("close")
            } else {
                Color.clear.frame(width: 44, height: 44) // keeps the title in the middle
            }
            Text(verbatim: title)
                .font(.custom(Lettering.face(weight), size: 20, relativeTo: .title3))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("screen-title")
            // Without its own size an empty trailing space would take half the screen's height.
            trailing.frame(minWidth: 44, minHeight: 44).fixedSize()
        }
        .foregroundStyle(Theme.text(scheme))
    }

    #if os(macOS)
    private static var back: String { "chevron.left" }
    private static var backName: LocalizedStringKey { "Back" }
    #else
    private static var back: String { "xmark" }
    private static var backName: LocalizedStringKey { "Close" }
    #endif
}

extension ScreenHeader where Trailing == Color {
    init(title: String, close: (() -> Void)? = nil) {
        self.init(title: title, close: close) { Color.clear }
    }
}

/// The button that holds a screen's other actions.
struct MoreMenu<Content: View>: View {
    var symbol = "ellipsis"
    var name: LocalizedStringKey = "More"
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu { content } label: {
            Image(systemName: symbol).font(.title3).frame(width: 44, height: 44).contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .foregroundStyle(Theme.text(scheme))
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier("more")
    }
}

enum Pasteboard {
    static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
