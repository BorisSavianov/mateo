import SwiftUI

/// The app's sections: four tabs on the iPhone. The Mac has them in the sidebar, with the analysis board below.
enum AppSection: String, CaseIterable, Identifiable {
    case play, puzzles, games, progress, analysis

    static let main: [AppSection] = [.play, .puzzles, .games, .progress]

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .play: "Play"
        case .puzzles: "Puzzles"
        case .games: "Games"
        case .progress: "Progress"
        case .analysis: "Analysis board"
        }
    }

    var symbol: String {
        switch self {
        case .play: "checkerboard.rectangle"
        case .puzzles: "diamond.inset.filled"
        case .games: "chart.xyaxis.line"
        case .progress: "chart.bar"
        case .analysis: "square.grid.2x2"
        }
    }
}

/// Everything in a section but Play, which shares its board with the game.
struct SectionScreen: View {
    let app: AppModel
    let section: AppSection

    var body: some View {
        switch section {
        case .play: EmptyView()
        case .puzzles: PuzzlesScreen(app: app)
        case .games: GamesScreen(app: app)
        case .progress: ProgressScreen(app: app)
        case .analysis: AnalysisScreen(app: app)
        }
    }
}

#if os(macOS)
struct Sidebar: View {
    let app: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(AppSection.main) { line($0) }
            Spacer().frame(height: 20)
            line(.analysis)
            Button { app.importGames() } label: { row("Import a PGN file", symbol: "square.and.arrow.down", chosen: false) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sidebar-import")
            Spacer(minLength: 0)
            if let line = app.sync?.line {
                SettingsLink { Text(verbatim: line).font(.caption).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.secondary(scheme))
                    .padding(.horizontal, 10)
                    .accessibilityIdentifier("sync-line")
            }
        }
        .foregroundStyle(Theme.text(scheme))
        .padding(EdgeInsets(top: 52, leading: 10, bottom: 16, trailing: 10))
        .frame(width: 176)
        .background(Theme.pill(scheme).opacity(0.45))
        .ignoresSafeArea()
    }

    private func line(_ section: AppSection) -> some View {
        let chosen = section == app.section
        return Button { app.section = section } label: { row(section.name, symbol: section.symbol, chosen: chosen) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(chosen ? .isSelected : [])
            .accessibilityIdentifier("section-\(section.rawValue)")
    }

    private func row(_ name: LocalizedStringResource, symbol: String, chosen: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Theme.accent(scheme)).frame(width: 22).accessibilityHidden(true)
            Text(name).fontWeight(chosen ? .semibold : .regular).lineLimit(1).minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
        .padding(.horizontal, 10)
        .background(chosen ? Theme.pill(scheme) : .clear, in: .rect(cornerRadius: 9))
        .contentShape(.rect)
    }
}
#endif
