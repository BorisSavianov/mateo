import SwiftUI

@main
struct MateoApp: App {
    @State private var model = AppModel()
    #if MATEO_TEST && os(macOS)
    @NSApplicationDelegateAdaptor private var delegate: TrialDelegate
    @Environment(\.openWindow) private var openWindow
    #elseif MATEO_TEST
    @UIApplicationDelegateAdaptor private var delegate: TrialDelegate
    #endif

    var body: some Scene {
        #if os(macOS)
        Window("Mateo", id: "board") {
            BoardScreen(model: model)
                .frame(minWidth: 960, minHeight: 640)
                #if MATEO_TEST
                .task { if TrialOptions.open { openWindow(id: "devices") } }
                #endif
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Start Again") { model.startAgain() }
                    .keyboardShortcut("n")
            }
            CommandGroup(replacing: .pasteboard) {
                Button("Copy Position") { model.copyPosition() }
                    .keyboardShortcut("c")
            }
            CommandMenu("Board") {
                Button("Turn Board") { model.board.turn() }
                    .keyboardShortcut("r")
            }
            #if MATEO_TEST
            CommandMenu(Text(verbatim: "Test")) {
                Button { openWindow(id: "devices") } label: { Text(verbatim: "Devices") }
            }
            #endif
        }
        #if MATEO_TEST
        Window(Text(verbatim: "Devices"), id: "devices") {
            DeviceTrialScreen()
                .frame(minWidth: 480, minHeight: 760)
        }
        #endif
        #else
        WindowGroup {
            BoardScreen(model: model)
        }
        #endif
    }
}
