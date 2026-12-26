import BoardUI
import SwiftUI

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
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.text(scheme))
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            #if os(macOS)
            .background(Theme.pill(scheme), in: .rect(cornerRadius: 16))
            #endif
            .contentShape(.rect)
            .opacity(enabled ? configuration.isPressed ? 0.55 : 1 : 0.45)
    }
}
