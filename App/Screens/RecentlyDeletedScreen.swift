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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 8) {
            ScreenHeader(title: String(localized: "Recently Deleted"), close: close)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("Deleted games are kept for 30 days.")
                        .font(.subheadline).foregroundStyle(Theme.secondary(scheme)).padding(.vertical, 8)
                    if let games, games.isEmpty {
                        Text("Nothing deleted").frame(maxWidth: .infinity).padding(.top, 32)
                    }
                    ForEach(games ?? []) { game in
                        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                        layout {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: LibraryWording.headline(game)).font(.custom(Lettering.face(weight), size: 19, relativeTo: .body))
                                Text(verbatim: LibraryWording.detail(game)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                                Text(verbatim: LibraryWording.daysLeft(game.daysLeft ?? 0)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            Button("Restore") { restore(game.id) }
                                .buttonStyle(MainButton(wide: false))
                                .accessibilityIdentifier("restore")
                        }
                        .padding(.vertical, 8)
                        Divider()
                    }
                }
            }
        }
        .foregroundStyle(Theme.text(scheme))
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
