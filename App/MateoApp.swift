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
        Window("About Mateo", id: "about") { AboutScreen() }
            .windowStyle(.hiddenTitleBar)
            .windowResizability(.contentSize)
            .restorationBehavior(.disabled)
            .defaultLaunchBehavior(.suppressed)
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
        } else if TestHooks.screen == "analysis" {
            TestScreen(app: model)
                #if os(macOS)
                .task { if Snapshot.wanted { await Snapshot.take(model) } }
                #endif
        } else if TestHooks.reviewMoves != nil {
            ReviewLauncher(app: model)
                #if os(macOS)
                .task { if Snapshot.wanted { await Snapshot.take(model) } }
                #endif
        } else {
            RootView(app: model)
                #if os(macOS)
                .task { if Snapshot.wanted { await Snapshot.take(model) } }
                #else
                .task { await TestHooks.show(model) }
                #endif
        }
        #else
        RootView(app: model)
        #endif
    }
}

#if os(macOS)
/// The menus and their shortcuts. Each entry is a view, so that it follows the game: a menu's own content
/// isn't worked out again when the game changes.
private struct GameCommands: Commands {
    let app: AppModel

    var body: some Commands {
        CommandGroup(replacing: .appInfo) { AboutEntry() }
        CommandGroup(replacing: .newItem) {
            Entry(app: app, kind: .newGame).keyboardShortcut("n")
            Button("Import a PGN File…") { app.importGames() }.keyboardShortcut("o")
        }
        CommandGroup(replacing: .textEditing) { Button("Search Games") { app.searchGames() }.keyboardShortcut("f") }
        CommandGroup(replacing: .undoRedo) { Entry(app: app, kind: .takeBack).keyboardShortcut("z") }
        // In a text field these do what they do everywhere. Elsewhere, Copy takes the position on the board.
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { Typing.send(#selector(NSText.cut(_:))) }.keyboardShortcut("x")
            Entry(app: app, kind: .copy).keyboardShortcut("c")
            Button("Paste") { Typing.send(#selector(NSText.paste(_:))) }.keyboardShortcut("v")
            Button("Select All") { Typing.send(#selector(NSText.selectAll(_:))) }.keyboardShortcut("a")
        }
        CommandGroup(before: .toolbar) {
            ForEach(Array(AppSection.main.enumerated()), id: \.element) { index, section in
                Button { app.go(to: section) } label: { Text(section.name) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
        }
        CommandMenu("Game") {
            // The arrow keys do the same, but in the window: here they would be taken from every other window.
            Entry(app: app, kind: .hint).keyboardShortcut("h", modifiers: [.command, .shift])
            Divider()
            Entry(app: app, kind: .previous)
            Entry(app: app, kind: .next)
            Divider()
            Entry(app: app, kind: .turn).keyboardShortcut("r")
            Divider()
            Entry(app: app, kind: .offerDraw)
            Entry(app: app, kind: .startAgain)
            Entry(app: app, kind: .finishLater)
            Entry(app: app, kind: .resign)
        }
    }
}

private struct AboutEntry: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View { Button("About Mateo") { openWindow(id: "about") } }
}

/// Words being typed, which come before the board.
@MainActor private enum Typing {
    static var field: NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }
    static func send(_ action: Selector) { NSApp.sendAction(action, to: nil, from: nil) }
}

private struct Entry: View {
    enum Kind { case newGame, takeBack, copy, previous, next, turn, hint, offerDraw, startAgain, finishLater, resign }
    let app: AppModel
    let kind: Kind

    var body: some View {
        let game = app.game
        switch kind {
        // Entries with a shortcut are never dimmed. A menu learns that an entry is no longer dimmed only when it's
        // opened, and until then its shortcut would do nothing. The model knows when there's nothing to do.
        case .newGame: Button("New Game") { app.chooseNewGame() }
        case .takeBack: Button("Take Back") {
            if let field = Typing.field { field.undoManager?.undo() } else if let screen = app.screenActions { screen.takeBack() } else { app.game?.takeBack() }
        }
        case .copy: Button("Copy Position") { if Typing.field != nil { Typing.send(#selector(NSText.copy(_:))) } else { copy() } }
        case .previous: Button("Previous Move") { app.game?.step(-1) }.disabled(game == nil || game?.place == 0)
        case .next: Button("Next Move") { app.game?.step(1) }.disabled(game?.lookingBack != true)
        case .turn: Button("Turn Board") { app.board.turn() }
        case .hint: Button("Hint") { if let screen = app.screenActions { screen.hint() } else { app.game?.showHint() } }
        case .offerDraw: Button("Offer a Draw") { app.game?.offerDraw() }.disabled(game?.session.canOfferDraw != true)
        case .startAgain: Button("Start Again") { app.game?.question = .startAgain }.disabled(game?.isOver != false)
        case .finishLater: Button("Finish Later") { app.finishLater() }.disabled(game == nil)
        case .resign: Button("Resign") { app.game?.question = .resign }.disabled(game?.isOver != false)
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString((app.game?.shown ?? app.board.game).position.fen, forType: .string)
    }
}
#endif
