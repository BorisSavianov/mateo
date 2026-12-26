import BoardUI
import GameSession
import SwiftUI

/// How the computer behaves, what you hear and feel, and the contrast.
struct SettingsForm: View {
    @Bindable var app: AppModel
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
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .foregroundStyle(Theme.text(scheme))
        .tint(Theme.main(scheme))
    }

    private func note(_ words: LocalizedStringKey) -> some View {
        Text(words).foregroundStyle(Theme.secondary(scheme))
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
