import BoardUI
import SwiftUI

/// The one thing a screen is for: a solid bar of `hot`.
struct MainButton: ButtonStyle {
    var wide = true
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .voice(.action)
            .foregroundStyle(enabled ? .onHot : .soft)
            .multilineTextAlignment(.center)
            // A word is never broken. Beside other things the button keeps its width, and they give way.
            .fixedSize(horizontal: !wide, vertical: false)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? Target.bar : Target.least)
            .background(enabled ? Tone.hot : .wash, ignoresSafeAreaEdges: [])
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// Any other button with words only: a framed cell.
struct QuietButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .voice(.action)
            .foregroundStyle(enabled ? .ink : .soft)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Target.least)
            .background(configuration.isPressed ? Tone.wash : .paper, ignoresSafeAreaEdges: [])
            .overlay { Rectangle().strokeBorder(enabled ? Tone.ink : Tone.soft, lineWidth: enabled ? Stroke.block : Stroke.hair) }
            .contentShape(.rect)
    }
}

/// One choice out of a few, side by side, the chosen one solid. At the largest text sizes they stack.
struct Choice<Value: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title).font(.subheadline).foregroundStyle(.soft)
            let stacked = typeSize.isAccessibilitySize
            let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                ForEach(options, id: \.value) { option in
                    let chosen = option.value == selection
                    Button { selection = option.value } label: {
                        Text(verbatim: option.name)
                            .voice(.action)
                            .foregroundStyle(chosen ? .paper : .ink)
                            .frame(maxWidth: .infinity, minHeight: Target.least)
                            .background(chosen ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
                            .overlay(alignment: stacked ? .top : .leading) {
                                if option.value != options.first?.value {
                                    Rectangle().fill(.ink).frame(width: stacked ? nil : Stroke.hair, height: stacked ? Stroke.hair : nil)
                                }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            .padding(Stroke.block)
            .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }
}

/// A ruled row that leads somewhere.
struct PlaceRow: View {
    let title: LocalizedStringResource
    var detail: String?
    let open: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: open) {
            HStack(spacing: Space.l) {
                Text(title).voice(.action).foregroundStyle(enabled ? .ink : .soft).multilineTextAlignment(.leading)
                Spacer(minLength: Space.s)
                if let detail { Text(verbatim: detail).foregroundStyle(.soft).multilineTextAlignment(.trailing) }
                if enabled { Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.ink).accessibilityHidden(true) }
            }
            .font(.body)
            .frame(maxWidth: .infinity, minHeight: Target.bar)
            .contentShape(.rect)
        }
        .buttonStyle(RowStyle())
        .overlay(alignment: .bottom) { Rule() }
    }
}

/// Doesn't dim a row that leads nowhere just now: its words are still there to be read.
struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}

/// A cell of a ruled row of actions, as under the board.
struct CellStyle: ButtonStyle {
    var main = false

    func makeBody(configuration: Configuration) -> some View {
        CellLabel(configuration.label, main: main)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// The look of a cell, also for a menu's label.
struct CellLabel<Label: View>: View {
    private let label: Label
    private let main: Bool
    @Environment(\.isEnabled) private var enabled

    init(_ label: Label, main: Bool = false) {
        self.label = label
        self.main = main
    }

    var body: some View {
        label
            .voice(.action)
            .foregroundStyle(main ? Tone.onHot : enabled ? .ink : .soft)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Target.bar)
            .background(main ? Tone.hot : .paper, ignoresSafeAreaEdges: [])
            .overlay(alignment: .leading) { Rule(upright: true) }
            .contentShape(.rect)
    }
}

extension CellLabel where Label == Text {
    init(title: LocalizedStringKey) { self.init(Text(title)) }
}
