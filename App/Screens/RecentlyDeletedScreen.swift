import BoardUI
import Storage
import SwiftUI

/// Deleted games, with the days each one has left.
struct RecentlyDeletedScreen: View {
    let app: AppModel
    let close: () -> Void
    /// Told after a game came back.
    let changed: () -> Void
    @State private var games: [LibraryGame]?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: Space.s) {
            ScreenHeader(title: String(localized: "Recently Deleted"), close: close)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("Deleted games are kept for 30 days.")
                        .font(.subheadline).foregroundStyle(.soft).padding(.vertical, Space.s)
                    if let games, games.isEmpty {
                        VStack(spacing: Space.m) {
                            Text(verbatim: "1.").voice(.shout).accessibilityHidden(true)
                            Text("Nothing deleted").voice(.name)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, Space.xxl)
                    }
                    ForEach(games ?? []) { game in
                        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.s))
                        layout {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: LibraryWording.headline(game)).voice(.action)
                                Text(verbatim: LibraryWording.detail(game)).font(.subheadline).foregroundStyle(.soft)
                                Text(verbatim: LibraryWording.daysLeft(game.daysLeft ?? 0)).font(.subheadline).foregroundStyle(.soft)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            Button("Restore") { restore(game.id) }
                                .buttonStyle(MainButton(wide: false))
                                .accessibilityIdentifier("restore")
                        }
                        .padding(.vertical, Space.s)
                        Rule()
                    }
                }
            }
        }
        .foregroundStyle(.ink)
        .task { await read() }
    }

    private func read() async {
        games = (try? await app.database?.recentlyDeleted()) ?? []
    }

    private func restore(_ id: String) {
        Task {
            try? await app.database?.setDeleted(id, false)
            await read()
            await app.refresh() // an unfinished game is back on Play
            changed()
        }
    }
}
