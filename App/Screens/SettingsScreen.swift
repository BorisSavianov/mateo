import BoardUI
import GameSession
import Scanning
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
            .listRowBackground(Tone.wash.color(scheme))
            Section {
                Toggle("Computer can resign", isOn: $app.computerResigns)
            } footer: {
                note("It gives up only when it's far behind and has nothing left to hope for.")
            }
            .listRowBackground(Tone.wash.color(scheme))
            Section {
                if !app.player.isEmpty { Toggle("Sounds", isOn: $app.sounds) }
                #if os(iOS)
                Toggle("Haptics", isOn: $app.haptics)
                #endif
                Toggle("High contrast board", isOn: $app.highContrast)
            } footer: {
                note("The board also turns to high contrast when Increase Contrast is on in the system's settings.")
            }
            .listRowBackground(Tone.wash.color(scheme))
            RatingSetting(app: app)
            if let sync = app.sync { SyncSection(sync: sync) }
            #if os(iOS)
            ScanSection(store: app.scanStore)
            #endif
            Section {
                Button { showsAbout = true } label: {
                    HStack {
                        Text("About Mateo")
                        Spacer()
                        Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.soft).accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("about")
            }
            .listRowBackground(Tone.wash.color(scheme))
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .foregroundStyle(.ink)
        .tint(Tone.hot.color(scheme))
        .sheet(isPresented: $showsAbout) { AboutScreen() }
        #if MATEO_TEST && os(iOS)
        .task {
            guard TestHooks.wants(sheet: "about") else { return }
            try? await Task.sleep(for: .seconds(1))
            showsAbout = true
        }
        #endif
    }

    private func note(_ words: LocalizedStringKey) -> some View {
        Text(words).foregroundStyle(.soft)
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
                .foregroundStyle(.soft)
        }
        .listRowBackground(Tone.wash.color(scheme))
    }
}

#if os(iOS)
/// The scanning model can go again. It's offered anew at the next scan.
private struct ScanSection: View {
    let store: ScanModelStore
    @State private var installed: Bool
    @Environment(\.colorScheme) private var scheme

    init(store: ScanModelStore) {
        self.store = store
        _installed = State(initialValue: store.isInstalled)
    }

    var body: some View {
        if installed {
            Section {
                Button("Delete the scanning model") {
                    try? store.delete()
                    installed = store.isInstalled
                }
                .accessibilityIdentifier("delete-scanning")
            } footer: {
                Text("It takes up 23 MB. The next time you scan a board, you can download it again.").foregroundStyle(.soft)
            }
            .listRowBackground(Tone.wash.color(scheme))
        }
    }
}

struct SettingsScreen: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.m) {
                Text("Settings").voice(.name)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { dismiss() }
                    .voice(.action)
                    .frame(minWidth: Target.least, minHeight: Target.least)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.l)
            SettingsForm(app: app)
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
    }
}
#endif
