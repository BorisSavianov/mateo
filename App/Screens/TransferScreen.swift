import BoardUI
import Storage
import SwiftUI

/// How an import or export is going, what came of it, and "Which player are you?".
struct TransferScreen: View {
    let app: AppModel
    let transfer: TransferModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                switch transfer.step {
                case .idle: EmptyView()
                case .importing(let done): progress(String(localized: "Importing games"), done)
                case .exporting(let done): progress(String(localized: "Exporting games"), done)
                case .imported(let summary): imported(summary)
                case .failed(let problem):
                    title(problem)
                    Button("Done") { transfer.close() }.buttonStyle(MainButton())
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Theme.text(scheme))
        .background(PageBackground())
        .interactiveDismissDisabled()
        .presentationDetents([.large]) // with the list showing above, the audit reads it as unlabelled text
        #if os(macOS)
        .frame(width: 420, height: 440)
        #endif
    }

    private func title(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.custom(Lettering.face(weight), size: 23, relativeTo: .title3))
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("transfer-title")
    }

    @ViewBuilder private func progress(_ text: String, _ done: Double) -> some View {
        title(text)
        ProgressView(value: done).tint(Theme.accent(scheme)).accessibilityLabel(Text(verbatim: text))
        Button("Stop") { transfer.stop() }.buttonStyle(QuietButton())
    }

    @ViewBuilder private func imported(_ summary: ImportSummary) -> some View {
        title(LibraryWording.added(summary))
        ForEach(LibraryWording.notes(summary), id: \.self) { note in
            Text(verbatim: note).font(.subheadline).foregroundStyle(Theme.secondary(scheme)).multilineTextAlignment(.center)
        }
        if summary.players.isEmpty {
            Button("Done") { transfer.close() }.buttonStyle(MainButton()).accessibilityIdentifier("import-done")
        } else {
            Text("Which player are you?").font(.custom(Lettering.face(weight), size: 20, relativeTo: .title3)).padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            ForEach(summary.players) { player in
                Button { choose(player) } label: {
                    Text(player.games == 1 ? String(localized: "\(player.name), 1 game") : String(localized: "\(player.name), \(player.games) games"))
                }
                .buttonStyle(QuietButton())
                .accessibilityIdentifier("player")
            }
            Button("Neither") { choose(nil) }.buttonStyle(QuietButton()).accessibilityIdentifier("neither")
        }
    }

    private func choose(_ player: ImportedName?) {
        guard let database = app.database else { return }
        Task { await transfer.choose(player, in: database, names: app.names) }
    }
}
