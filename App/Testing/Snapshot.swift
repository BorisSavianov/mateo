#if MATEO_TEST && os(macOS)
import AppKit

/// With -snapshot the test version prints a picture of its window and its menus, then quits.
/// It draws its own views, so it needs no permission to record the screen.
@MainActor
enum Snapshot {
    static var wanted: Bool { ProcessInfo.processInfo.arguments.contains("-snapshot") }

    static func take() async {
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
}
#endif
