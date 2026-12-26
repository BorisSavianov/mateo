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

    /// -show new, game, back, over or settings goes there first.
    private static func go(_ app: AppModel) async {
        while app.database == nil { try? await Task.sleep(for: .milliseconds(50)) }
        switch UserDefaults.standard.string(forKey: "show") {
        case "new": app.chooseNewGame()
        case "game", "back", "over": if let latest = app.unfinished.first { app.resume(latest) }
        default: break
        }
        try? await Task.sleep(for: .seconds(1))
        switch UserDefaults.standard.string(forKey: "show") {
        case "back": app.game?.step(-3)
        case "over": app.game?.resign()
        default: break
        }
        try? await Task.sleep(for: .seconds(1))
    }
}
#endif
