import BoardUI
import SwiftUI
#if os(macOS)
import AppKit
#endif

#if os(iOS)
/// Room at the top in a window on iPad, where the system draws the window's buttons over the first line
/// and leaves too little safe area for them. Mateo is an iPhone app, so an iPad runs it in such a window.
struct RoomForWindowButtons: ViewModifier {
    @State private var top: CGFloat = 0
    private static let onIPad = UIDevice.current.model == "iPad"

    func body(content: Content) -> some View {
        content
            .padding(.top, Self.onIPad && top < Space.xl ? Space.xxl : 0)
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { top = $0 }
    }
}
#endif

/// The top of a screen: a way back, the title in the middle, and at most one button after it.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var close: (() -> Void)?
    @ViewBuilder var trailing: Trailing
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        HStack(spacing: Space.s) {
            if let close {
                Button(action: close) { Image(systemName: Self.back).font(.title3.weight(.heavy)).frame(minWidth: Target.least, minHeight: Target.least).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel(Text(Self.backName))
                    .accessibilityIdentifier("close")
            }
            Text(verbatim: title)
                .voice(.name)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("screen-title")
            // Without its own size an empty trailing space would take half the screen's height.
            trailing.frame(minWidth: 44, minHeight: 44).fixedSize()
        }
        .foregroundStyle(.ink)
        .padding(.bottom, Space.xs)
        .overlay(alignment: .bottom) { Rule(thickness: Stroke.block) }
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
            Image(systemName: symbol).font(.title3.weight(.heavy)).frame(width: Target.least, height: Target.least).contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .foregroundStyle(.ink)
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
