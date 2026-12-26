import SwiftUI

@main
struct MateoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        #if os(macOS)
        Window("Mateo", id: "board") {
            BoardScreen(model: model)
                .frame(minWidth: 960, minHeight: 640)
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
        }
        #else
        WindowGroup {
            BoardScreen(model: model)
        }
        #endif
    }
}
