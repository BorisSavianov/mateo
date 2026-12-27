import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif

/// Something sync can't decide by itself.
public enum SyncQuestion: Sendable, Equatable {
    /// "Add" or "Keep on This Device Only".
    case otherAccount
    /// "Upload Again".
    case uploadAgain
}

/// What the screens need to know about sync, and what they can ask of it.
@MainActor
@Observable
public final class SyncModel {
    public private(set) var status = SyncStatus.off
    public internal(set) var held = HeldCounts()
    /// The game on the board. It becomes the second version if both devices played on.
    public private(set) var openGame: String?
    /// A line about the open game, such as "Continued on your iPhone".
    public private(set) var notice: String?
    public private(set) var openGameWasDeleted = false
    /// Goes up whenever something arrived, so that lists, settings and the board are read again.
    public private(set) var arrivals = 0

    private let syncer: Syncer
    private let database: GameDatabase
    private let otherDevice: String
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var listening = false
    @ObservationIgnored private var holding: Task<Void, Never>?

    /// `otherDevice` is "Mac" or "iPhone": the one this isn't.
    public init(syncer: Syncer, database: GameDatabase, otherDevice: String) {
        self.syncer = syncer
        self.database = database
        self.otherDevice = otherDevice
    }

    // MARK: The app

    /// Keeps a game back that changes every few seconds. nil lets it go.
    public func hold(_ game: String?, for reason: HoldReason) {
        holding = Task { [syncer, previous = holding] in
            await previous?.value
            await syncer.hold(game, for: reason)
        }
    }

    /// The app was opened or came back.
    public func opened() async {
        if !listening {
            listening = true
            Task { [weak self, updates = syncer.updates] in
                for await update in updates { self?.take(update) }
            }
            await syncer.start()
        } else {
            await syncer.ask()
        }
        await count()
        guard tasks.isEmpty else { return }
        tasks = [
            Task { [syncer] in await syncer.watch() },
            Task { [weak self, syncer] in
                while (try? await Task.sleep(for: .seconds(5))) != nil {
                    await syncer.tick()
                    await self?.count()
                }
            },
        ]
    }

    /// You left the iPhone app. Returns once what could be sent has been.
    public func left() async {
        await holding?.value
        for task in tasks { task.cancel() }
        tasks = []
        #if canImport(UIKit)
        // Asks iOS for the time to finish (A-028).
        let app = UIApplication.shared
        var time = UIBackgroundTaskIdentifier.invalid
        let end = {
            if time != .invalid { app.endBackgroundTask(time) }
            time = .invalid
        }
        time = app.beginBackgroundTask(withName: "Sync", expirationHandler: end)
        defer { end() }
        #endif
        await syncer.leaving()
    }

    /// The board shows this game now, or none.
    public func follow(_ game: String?) {
        openGame = game
        notice = nil
        openGameWasDeleted = false
    }

    // MARK: What you can do

    public var isOn: Bool { status != .off }
    public func setOn(_ on: Bool) async { await syncer.setOn(on) }
    public func addToAccount() async { await syncer.addToAccount() }
    public func keepOnThisDevice() async { await syncer.keepOnThisDevice() }
    public func uploadAgain() async { await syncer.uploadAgain() }
    public func tryAgain() async { await syncer.retry() }
    /// After a damaged database was replaced.
    public func getEverythingAgain() async { await syncer.fetchEverythingAgain() }

    // MARK: What to say

    /// The line for Settings and the Mac's sidebar, or nil while all is well.
    public var line: String? {
        switch status {
        case .on, .off: nil
        case .signedOut: "Not syncing. You're signed out of iCloud."
        case .unavailable: "Not syncing. iCloud isn't available right now."
        case .otherAccount: "Not syncing. A different iCloud account is signed in."
        case .emptied: "Not syncing. The app's data was deleted from iCloud."
        case .full: "Not syncing. Your iCloud storage is full."
        case .failing: "Not syncing."
        }
    }

    public var question: SyncQuestion? {
        switch status {
        case .otherAccount: .otherAccount
        case .emptied: .uploadAgain
        default: nil
        }
    }

    public var heldLines: [String] {
        var lines: [String] = []
        if held.newer == 1 { lines.append("1 game needs the newer version of this app.") }
        if held.newer > 1 { lines.append("\(held.newer) games need the newer version of this app.") }
        if held.unreadable == 1 { lines.append("1 record can't be read.") }
        if held.unreadable > 1 { lines.append("\(held.unreadable) records can't be read.") }
        return lines
    }

    // MARK: What happened

    func take(_ update: SyncUpdate) {
        switch update {
        case .status(let new):
            status = new
        case .changes(let changes):
            arrivals += 1
            guard let open = openGame else { return }
            for case .secondVersion(of: open, let id) in changes {
                openGame = id
                return
            }
            for case .game(open, let grew, let deleted) in changes {
                openGameWasDeleted = deleted
                if deleted {
                    notice = "Deleted on your \(otherDevice)"
                } else if grew {
                    notice = "Continued on your \(otherDevice)"
                }
            }
        }
    }

    private func count() async {
        if let counts = try? await database.heldCounts(), counts != held { held = counts }
    }
}
