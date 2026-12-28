import BoardUI
import ChessCore
import Storage
import SwiftUI

/// Chooses an opening to practise against: the usual ones, all by family, or a search.
struct OpeningScreen: View {
    let list: OpeningList
    @Binding var opening: [Move]?
    @State private var search = ""
    @State private var family: OpeningList.Family?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.m) {
                if let family {
                    Button { self.family = nil } label: {
                        Image(systemName: "chevron.left").frame(minWidth: 44, minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("All openings"))
                    header(Text(verbatim: family.name))
                } else {
                    header(Text("Opening"))
                }
                Spacer()
                Button("Done") { dismiss() }
                    .voice(.action)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.m)
            if family == nil {
                TextField(text: $search, prompt: Text("Search").foregroundStyle(.soft)) { Text("Search by name or code") }
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: Target.least)
                    .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block) }
                    .padding(.horizontal, Space.xl)
                    .padding(.vertical, Space.s)
                    .accessibilityIdentifier("opening-search")
            }
            List { rows.listRowBackground(Color.clear).listRowSeparatorTint(Tone.ink.color(scheme)) }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
        #if os(macOS)
        .frame(width: 460, height: 560)
        #endif
    }

    private func header(_ text: Text) -> some View {
        text.voice(.name)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var rows: some View {
        let found = list.search(search)
        if let family {
            ForEach(family.lines) { line($0) }
        } else if !search.isEmpty {
            if found.isEmpty {
                VStack(spacing: Space.m) {
                    Stamp(mark: "?", voice: .headline)
                    Text("No opening has that name or code.").multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, Space.xxl)
                .listRowSeparator(.hidden)
            }
            ForEach(found.prefix(200)) { line($0) }
        } else {
            row(String(localized: "Their choice"), detail: String(localized: "The computer plays what a person would"), chosen: opening == nil) { choose(nil) }
                .accessibilityIdentifier("any-opening")
            Section { ForEach(list.usual) { line($0) } } header: { title("Often played") }
            Section { ForEach(list.families) { entry($0) } } header: { title("All openings") }
        }
    }

    private func title(_ words: LocalizedStringKey) -> some View {
        Text(words).font(.subheadline).foregroundStyle(.soft)
    }

    @ViewBuilder private func entry(_ family: OpeningList.Family) -> some View {
        if family.lines.count == 1 { line(family.main) } else {
            Button { self.family = family } label: {
                HStack {
                    Text(verbatim: family.name)
                    Spacer(minLength: 8)
                    Text(verbatim: "\(family.lines.count)").font(.subheadline).foregroundStyle(.soft).monospacedDigit()
                    Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.soft).accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(family.name), \(family.lines.count) lines"))
        }
    }

    private func line(_ line: OpeningLine) -> some View {
        row(line.opening.name, detail: OpeningList.text(line.moves), chosen: opening == line.moves) { choose(line.moves) }
    }

    private func row(_ name: String, detail: String, chosen: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: name)
                    Text(verbatim: detail).font(.subheadline).foregroundStyle(.soft)
                }
                Spacer(minLength: 8)
                if chosen { Image(systemName: "checkmark").foregroundStyle(.hot).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }

    private func choose(_ moves: [Move]?) {
        opening = moves
        dismiss()
    }
}
