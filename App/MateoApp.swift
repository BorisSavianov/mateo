import SwiftUI

@main
struct MateoApp: App {
    @State private var model = AppModel()
    #if MATEO_TEST
    @State private var checks = BoardModel()
    #endif
    #if MATEO_TEST && os(macOS)
    @NSApplicationDelegateAdaptor private var delegate: TrialDelegate
    @Environment(\.openWindow) private var openWindow
    #elseif MATEO_TEST
    @UIApplicationDelegateAdaptor private var delegate: TrialDelegate
    #endif

    var body: some Scene {
        #if os(macOS)
        Window("Mateo", id: "board") {
            firstScreen
                .frame(minWidth: 960, minHeight: 640)
                #if MATEO_TEST
                .task { if TrialOptions.open { openWindow(id: "devices") } }
                #endif
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            GameCommands(app: model)
            #if MATEO_TEST
            CommandMenu(Text(verbatim: "Test")) {
                Button { openWindow(id: "devices") } label: { Text(verbatim: "Devices") }
            }
            #endif
        }
        Settings {
            SettingsForm(app: model).frame(width: 440).fixedSize(horizontal: false, vertical: true)
        }
        #if MATEO_TEST
        Window(Text(verbatim: "Devices"), id: "devices") {
            DeviceTrialScreen()
                .frame(minWidth: 480, minHeight: 760)
        }
        #endif
        #else
        WindowGroup { firstScreen }
        #endif
    }

    @ViewBuilder private var firstScreen: some View {
        #if MATEO_TEST
        if TestHooks.startsOnBoard {
            BoardScreen(model: checks)
        } else {
            RootView(app: model)
                #if os(macOS)
                .task { if Snapshot.wanted { await Snapshot.take(model) } }
                #endif
        }
        #else
        RootView(app: model)
        #endif
    }
}

#if os(macOS)
/// The menus and their shortcuts.
private struct GameCommands: Commands {
    let app: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Game") { app.chooseNewGame() }
                .keyboardShortcut("n")
                .disabled(app.database == nil || app.place == .newGame)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Take Back") { app.game?.takeBack() }
                .keyboardShortcut("z")
                .disabled(app.game?.session.canTakeBack != true)
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Copy Position") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString((app.game?.shown ?? app.board.game).position.fen, forType: .string)
            }
            .keyboardShortcut("c")
        }
        CommandMenu("Game") {
            Button("Previous Move") { app.game?.step(-1) }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .disabled(app.game == nil || app.game?.place == 0)
            Button("Next Move") { app.game?.step(1) }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .disabled(app.game?.lookingBack != true)
            Divider()
            Button("Turn Board") { app.board.turn() }
                .keyboardShortcut("r")
            Divider()
            Button("Start Again") { app.game?.question = .startAgain }
                .disabled(app.game.map(\.isOver) ?? true)
            Button("Finish Later") { app.finishLater() }
                .disabled(app.game == nil)
            Button("Resign") { app.game?.question = .resign }
                .disabled(app.game.map(\.isOver) ?? true)
        }
    }
}
#endif
