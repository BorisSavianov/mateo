import SwiftUI

/// The app's sections: tabs on the iPhone, the sidebar on the Mac.
enum AppSection: String, CaseIterable, Identifiable {
    case play, puzzles

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .play: "Play"
        case .puzzles: "Puzzles"
        }
    }

    var symbol: String {
        switch self {
        case .play: "checkerboard.rectangle"
        case .puzzles: "diamond.inset.filled"
        }
    }
}

#if os(macOS)
struct Sidebar: View {
    @Bindable var app: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(AppSection.allCases) { section in
                let chosen = section == app.section
                Button { app.section = section } label: {
                    HStack(spacing: 12) {
                        Image(systemName: section.symbol).foregroundStyle(Theme.accent(scheme)).frame(width: 22).accessibilityHidden(true)
                        Text(section.name).fontWeight(chosen ? .semibold : .regular)
                    }
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                    .padding(.horizontal, 12)
                    .background(chosen ? Theme.pill(scheme) : .clear, in: .rect(cornerRadius: 9))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("section-\(section.rawValue)")
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.text(scheme))
        .padding(EdgeInsets(top: 52, leading: 10, bottom: 16, trailing: 10))
        .frame(width: 176)
        .background(Theme.pill(scheme).opacity(0.45))
        .ignoresSafeArea()
    }
}
#endif
