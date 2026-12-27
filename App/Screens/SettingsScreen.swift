import BoardUI
import GameSession
import Storage
import SwiftUI

/// How the computer behaves, what you hear and feel, and the contrast.
struct SettingsForm: View {
    @Bindable var app: AppModel
    @State private var showsAbout = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Form {
            Section {
                Picker("Computer's pace", selection: $app.pace) {
                    Text("Natural").tag(Pace.natural)
                    Text("Instant").tag(Pace.instant)
                }
            } footer: {
                note("At a natural pace the computer takes a little time for its moves, and more for a hard one.")
            }
            .listRowBackground(Theme.pill(scheme))
            Section {
                Toggle("Computer can resign", isOn: $app.computerResigns)
            } footer: {
                note("It gives up only when it's far behind and has nothing left to hope for.")
            }
            .listRowBackground(Theme.pill(scheme))
            Section {
                if !app.player.isEmpty { Toggle("Sounds", isOn: $app.sounds) }
                #if os(iOS)
                Toggle("Haptics", isOn: $app.haptics)
                #endif
                Toggle("High contrast board", isOn: $app.highContrast)
            } footer: {
                note("The board also turns to high contrast when Increase Contrast is on in the system's settings.")
            }
            .listRowBackground(Theme.pill(scheme))
            RatingSetting(app: app)
            if let sync = app.sync { SyncSection(sync: sync) }
            Section {
                Button { showsAbout = true } label: {
                    HStack {
                        Text("About Mateo")
                        Spacer()
                        Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Theme.secondary(scheme)).accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("about")
            }
            .listRowBackground(Theme.pill(scheme))
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .foregroundStyle(Theme.text(scheme))
        .tint(Theme.main(scheme))
        .sheet(isPresented: $showsAbout) { AboutScreen() }
    }

    private func note(_ words: LocalizedStringKey) -> some View {
        Text(words).foregroundStyle(Theme.secondary(scheme))
    }
}

/// The iCloud switch, what keeps it from syncing, and what only you can decide.
private struct SyncSection: View {
    let sync: SyncModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Section {
            Toggle("Sync with iCloud", isOn: Binding { sync.isOn } set: { on in Task { await sync.setOn(on) } })
                .accessibilityIdentifier("sync")
            if let line = sync.line { Text(verbatim: line).accessibilityIdentifier("sync-line") }
            switch sync.question {
            case .otherAccount:
                Button("Add my games to this account") { Task { await sync.addToAccount() } }
                Button("Keep on this device only") { Task { await sync.keepOnThisDevice() } }
            case .uploadAgain:
                Button("Upload again") { Task { await sync.uploadAgain() } }
                Button("Keep on this device only") { Task { await sync.keepOnThisDevice() } }
            case nil:
                if sync.status == .full || sync.status == .failing { Button("Try again") { Task { await sync.tryAgain() } } }
            }
            ForEach(sync.heldLines, id: \.self) { Text(verbatim: $0) }
        } footer: {
            Text("Your games, puzzles and settings are the same on your Mac and iPhone. They go through your own iCloud, and only you can read them.")
                .foregroundStyle(Theme.secondary(scheme))
        }
        .listRowBackground(Theme.pill(scheme))
    }
}

#if os(iOS)
struct SettingsScreen: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Settings").font(.custom(Lettering.face(weight), size: 26, relativeTo: .title2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.custom(Lettering.face(weight), size: 19, relativeTo: .title3))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            SettingsForm(app: app)
        }
        .foregroundStyle(Theme.text(scheme))
        .background(PageBackground())
    }
}
#endif
