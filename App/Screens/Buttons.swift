import BoardUI
import SwiftUI

/// The one thing a screen is for: a mulberry capsule with white words.
struct MainButton: ButtonStyle {
    var wide = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom(Lettering.face(weight), size: 19, relativeTo: .title3))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            // A word is never broken. Beside other things the button keeps its width, and they give way.
            .fixedSize(horizontal: !wide, vertical: false)
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 54 : 46)
            .background(Theme.main(scheme), in: .capsule)
            .contentShape(.capsule)
            .opacity(enabled ? configuration.isPressed ? 0.7 : 1 : 0.4)
    }
}

/// Any other button with words only.
struct QuietButton: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom(Lettering.face(weight), size: 17, relativeTo: .body))
            .foregroundStyle(Theme.text(scheme))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.pill(scheme), in: .capsule)
            .contentShape(.capsule)
            .opacity(enabled ? configuration.isPressed ? 0.6 : 1 : 0.45)
    }
}

/// One choice out of a few, side by side. At the largest text sizes they stand one under the other.
struct Choice<Value: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                ForEach(options, id: \.value) { option in
                    let chosen = option.value == selection
                    Button { selection = option.value } label: {
                        Text(verbatim: option.name)
                            .font(.custom(Lettering.face(weight), size: 17, relativeTo: .body))
                            .foregroundStyle(chosen ? Theme.chosenText(scheme) : Theme.text(scheme))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(chosen ? Theme.chosen(scheme) : .clear, in: .rect(cornerRadius: 22).inset(by: 3))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            .background(Theme.pill(scheme), in: .rect(cornerRadius: 22))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }
}

/// A line in a list on Play, with a symbol before it and an arrow after it.
struct PlaceRow: View {
    let title: LocalizedStringResource
    let symbol: String
    var detail: String?
    let open: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: open) {
            HStack(spacing: 16) {
                Image(systemName: symbol).foregroundStyle(enabled ? Theme.accent(scheme) : Theme.secondary(scheme)).frame(width: 28).accessibilityHidden(true)
                Text(title).foregroundStyle(enabled ? Theme.text(scheme) : Theme.secondary(scheme)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if let detail { Text(verbatim: detail).foregroundStyle(Theme.secondary(scheme)).multilineTextAlignment(.trailing) }
                if enabled { Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Theme.secondary(scheme)).accessibilityHidden(true) }
            }
            .font(.body)
            .frame(maxWidth: .infinity, minHeight: 54)
            .contentShape(.rect)
        }
        .buttonStyle(RowStyle())
    }
}

/// Doesn't dim a row that leads nowhere just now: its words are still there to be read.
private struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}
