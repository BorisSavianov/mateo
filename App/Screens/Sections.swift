import BoardUI
import SwiftUI

/// The app's sections: five tabs on the iPhone. The Mac has them in the sidebar, with the analysis board below.
enum AppSection: String, CaseIterable, Identifiable {
    case play, puzzles, learn, games, progress, analysis

    static let main: [AppSection] = [.play, .puzzles, .learn, .games, .progress]

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .play: "Play"
        case .puzzles: "Puzzles"
        case .learn: "Learn"
        case .games: "Games"
        case .progress: "Progress"
        case .analysis: "Analysis board"
        }
    }

    var symbol: String {
        switch self {
        case .play: "checkerboard.rectangle"
        case .puzzles: "diamond.inset.filled"
        case .learn: "book"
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
        case .learn: LearnScreen(app: app)
        case .games: GamesScreen(app: app)
        case .progress: ProgressScreen(app: app)
        case .analysis: AnalysisScreen(app: app)
        }
    }
}

#if os(macOS)
struct Sidebar: View {
    let app: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(AppSection.main) { line($0) }
            Spacer().frame(height: Space.xl)
            line(.analysis)
            Button { app.importGames() } label: { row("Import a PGN file", symbol: "square.and.arrow.down", chosen: false) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sidebar-import")
            Spacer(minLength: 0)
            if let line = app.sync?.line {
                SettingsLink { Text(verbatim: line).font(.caption).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.soft)
                    .padding(.horizontal, Space.m)
                    .accessibilityIdentifier("sync-line")
            }
        }
        .foregroundStyle(.ink)
        .padding(EdgeInsets(top: 52, leading: 0, bottom: Space.l, trailing: 0))
        .frame(width: 184)
        .background(.paper, ignoresSafeAreaEdges: [])
        .overlay(alignment: .trailing) { Rule(thickness: Stroke.block, upright: true) }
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
        HStack(spacing: Space.m) {
            Image(systemName: symbol).frame(width: 22).accessibilityHidden(true)
            Text(name).voice(.action).lineLimit(1).minimumScaleFactor(0.85)
        }
        .foregroundStyle(chosen ? .paper : .ink)
        .frame(maxWidth: .infinity, minHeight: Target.least, alignment: .leading)
        .padding(.horizontal, Space.l)
        .background(chosen ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
        .contentShape(.rect)
    }
}
#endif
