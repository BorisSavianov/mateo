#if MATEO_TEST && os(macOS)
import AppKit

/// With -snapshot the test version prints a picture of its window and its menus, then quits.
/// It draws its own views, so it needs no permission to record the screen.
@MainActor
enum Snapshot {
    static var wanted: Bool { ProcessInfo.processInfo.arguments.contains("-snapshot") }

    static func take(_ app: AppModel? = nil) async {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if arguments.contains("-light") { NSApp.appearance = NSAppearance(named: .aqua) }
        try? await Task.sleep(for: .seconds(1))
        guard let window = NSApp.windows.first(where: { $0.contentView != nil && $0.isVisible }),
              let view = window.contentView else { exit(1) }
        if arguments.contains("-smallest") {
            window.setContentSize(window.contentMinSize)
            try? await Task.sleep(for: .seconds(1))
        }
        if let app { await go(app) }
        // Games reads its list and works out names after it appears.
        if TestHooks.screen != nil { try? await Task.sleep(for: .seconds(2)) }
        try? await Task.sleep(for: .seconds(UserDefaults.standard.integer(forKey: "wait")))
        // -type "d4." presses these keys on the finished screen, with a dot for Return.
        if let keys = UserDefaults.standard.string(forKey: "type") {
            for key in keys { press(key == "." ? "\r" : String(key)) }
            try? await Task.sleep(for: .seconds(1))
        }
        print("W|\(Int(view.bounds.width))x\(Int(view.bounds.height))")
        for item in NSApp.mainMenu?.items ?? [] {
            item.submenu?.update()
            let entries = (item.submenu?.items ?? []).filter { !$0.isSeparatorItem }.map {
                $0.keyEquivalent.isEmpty ? $0.title : "\($0.title) [\($0.keyEquivalent)]"
            }
            print("N|\(item.submenu?.title ?? item.title): \(entries.joined(separator: ", "))")
        }
        if let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: picture)
            if let png = picture.representation(using: .png, properties: [:]) {
                print("S|\(png.base64EncodedString())")
            }
        }
        fflush(stdout)
        exit(0)
    }

    private static func menuState(_ title: String) {
        for menu in NSApp.mainMenu?.items.compactMap(\.submenu) ?? [] {
            menu.delegate?.menuNeedsUpdate?(menu)
            menu.update()
            if let item = menu.items.first(where: { $0.title == title }) { print("K|\(title) can be chosen: \(item.isEnabled)") }
        }
    }

    private static func press(_ key: String, code: UInt16 = 0, command: Bool = false) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }) else { return }
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: command ? .command : code == 123 ? [.function, .numericPad] : [],
                                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                                               characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code) else { continue }
            if command { NSApp.sendEvent(event); continue }
            window.sendEvent(event)
        }
    }

    private static func go(_ app: AppModel) async {
        await TestHooks.show(app)
        guard UserDefaults.standard.string(forKey: "show") == "typed" else { return }
        // As from the keyboard: d4, Return, and the left arrow twice once the reply has come.
        for key in ["d", "4", "\r"] { press(key) }
        try? await Task.sleep(for: .seconds(4))
        // Behind other windows the game rests, and then nothing here can work.
        print("K|resting: \(app.game?.session.state.isPaused ?? true)")
        print("K|\(app.game?.moves.joined(separator: " ") ?? "no game")")
        press("\u{F702}", code: 123); press("\u{F702}", code: 123)
        try? await Task.sleep(for: .seconds(0.5))
        print("K|at \(app.game?.place ?? -1) after two arrows")
        app.game?.returnToGame()
        // -front takes the screen for a moment, to press the keys as a person does.
        if ProcessInfo.processInfo.arguments.contains("-front") { NSApp.activate(ignoringOtherApps: true) }
        try? await Task.sleep(for: .seconds(0.5))
        press("z", code: 6, command: true)
        try? await Task.sleep(for: .seconds(0.5))
        print("K|\(app.game?.moves.count ?? -1) half-moves after Command-Z")
        for title in ["Take Back", "New Game", "Finish Later"] { menuState(title) }
    }
}
#endif
