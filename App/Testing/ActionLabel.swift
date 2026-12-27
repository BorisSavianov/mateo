import BoardUI
import SwiftUI

struct ActionLabel: View {
    let title: LocalizedStringKey
    let symbol: String
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Side by side, one height for every symbol, so the words under them line up. Stacked, as at the largest
    /// sizes, each takes the height it needs.
    @ScaledMetric(relativeTo: .body) private var symbolHeight = 22

    var body: some View {
        VStack(spacing: Space.s) {
            Image(systemName: symbol).imageScale(.large).frame(height: typeSize.isAccessibilitySize ? nil : symbolHeight).accessibilityHidden(true)
            Text(title)
                .voice(.action)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true) // a second line rather than "Turn b…"
        }
    }
}

/// The buttons under the boards of the test screens.
struct ActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.ink)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Target.bar)
            .background(.wash)
            .contentShape(.rect)
            .opacity(enabled ? configuration.isPressed ? 0.55 : 1 : 0.45)
    }
}
