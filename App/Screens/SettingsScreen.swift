import GameSession
import SwiftUI

/// The first settings: how the computer waits, what you feel, and the contrast.
struct SettingsForm: View {
    @Bindable var app: AppModel

    var body: some View {
        Form {
            Section {
                Picker("Computer's pace", selection: $app.pace) {
                    Text("Natural").tag(Pace.natural)
                    Text("Instant").tag(Pace.instant)
                }
            } footer: {
                Text("At a natural pace the computer takes up to five seconds for a hard move.")
            }
            Section {
                Toggle("Haptics", isOn: $app.haptics)
                Toggle("High contrast board", isOn: $app.highContrast)
            } footer: {
                Text("The board also turns to high contrast when Increase Contrast is on in the system's settings.")
            }
        }
        .formStyle(.grouped)
    }
}

#if os(iOS)
struct SettingsScreen: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsForm(app: app)
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
#endif
