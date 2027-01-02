import Foundation
import GRDB

public enum SyncStatus: Sendable, Equatable {
    /// The iCloud switch is off.
    case off
    case on
    case signedOut
    case unavailable
    case otherAccount
    /// The app's data was removed from iCloud.
    case emptied
    case full
    /// Saves have failed for a day.
    case failing
}

public enum SyncUpdate: Sendable, Equatable {
    case status(SyncStatus)
    case changes([CloudChange])
}

/// Why a game isn't sent at every change.
public enum HoldReason: Sendable {
    /// The devices play it over their own connection (section 11, rule 18).
    case link
    /// A friend's game in a call, for the same reason.
    case friend
    /// Its review is running, and saves as it goes (section 9).
    case review
}

/// Keeps the database and iCloud in step (data reference, sections 7 and 9). Nothing it does can remove a
/// record from the device or from iCloud.
public actor Syncer: CloudEngineDelegate {
    public nonisolated let updates: AsyncStream<SyncUpdate>
    private let feed: AsyncStream<SyncUpdate>.Continuation
    private let database: GameDatabase
    private let service: any CloudService
    private let known: Int
    private let now: @Sendable () -> Date

    public private(set) var status = SyncStatus.off
    private var engine: (any CloudEngine)?
    /// The last change of the connection that was asked for. They happen one after the other.
    private var connection: Task<Void, Never>?
    /// When each game still going on was first found unsent.
    private var waiting: [String: Date] = [:]
    /// Records that failed for no reason anybody can name, until the next time we ask.
    private var failed: Set<String> = []
    /// Records that change every few seconds just now.
    private var held: [HoldReason: String] = [:]
    private var edits: [String: Int] = [:]
    private var full = false
    private var limit = (records: 200, bytes: 1_500_000)
    private var lastBatch = (records: 0, bytes: 0)
    private var asked = Date.distantPast
    private var emptiedAt = Date.distantPast

    private static let unfinishedWait: TimeInterval = 60
    private static let askAfter: TimeInterval = 30

    public init(database: GameDatabase, service: any CloudService, known: Int? = nil, now: @escaping @Sendable () -> Date = { Date() }) {
        self.database = database
        self.service = service
        self.known = known ?? GameRecord.format
        self.now = now
        (updates, feed) = AsyncStream.makeStream()
    }

    // MARK: What the app does

    /// When the app starts.
    public func start() async {
        await told { try await database.readHeld(known: known) }
        await emptyOldDeletions()
        await ask()
    }

    /// When the app is opened or comes back, and every 30 seconds while it's open.
    public func ask() async {
        asked = now()
        await connect()
        guard engine != nil else { return }
        failed = []
        do {
            try await read()
        } catch CloudError.expired {
            try? await database.setCloud(.bookmark, nil)
            try? await read()
        } catch CloudError.zoneGone {
            // A zone this device has never seen isn't made yet.
            if (try? await database.cloud(.zone)) != nil { await halt() }
        } catch CloudError.other {
            await noteFailure()
        } catch {
            // No network, or the database couldn't take it. The bookmark stays, so it comes again.
        }
        await pass()
        await refresh()
    }

    /// Every few seconds while the app is open.
    public func tick() async {
        if now().timeIntervalSince(emptiedAt) >= 86400 { await emptyOldDeletions() }
        if now().timeIntervalSince(asked) >= Self.askAfter { return await ask() }
        // Stopped because something couldn't be saved: it starts again from the last saved state.
        if engine == nil { await connect() }
        await pass()
        await refresh()
    }

    /// Passes changes on whenever the database has new ones. Runs until it's cancelled.
    public func watch() async {
        let unsent = ValueObservation.tracking { try String.fetchAll($0, sql: "select name || ' ' || edit from record where unsent = 1") }
        do {
            for try await _ in unsent.values(in: database.pool) { await pass() }
        } catch {}
    }

    /// Tells Apple's engine what has changed. A game still going on waits a minute, unless `all`.
    public func pass(all: Bool = false) async {
        guard let engine, !full, let unsent = try? await database.unsentNames() else { return }
        var names: [String] = [], still: [String: Date] = [:]
        for entry in unsent where !failed.contains(entry.name) && !held.values.contains(entry.name) {
            if entry.waits {
                let since = waiting[entry.name] ?? now()
                still[entry.name] = since
                if !all, now().timeIntervalSince(since) < Self.unfinishedWait { continue }
            }
            names.append(entry.name)
        }
        waiting = still
        if !names.isEmpty { await engine.add(names) }
    }

    /// Keeps this game back for that reason. nil lets it go.
    public func hold(_ game: String?, for reason: HoldReason) async {
        let name = game.map { "game-" + $0 }
        guard name != held[reason] else { return }
        held[reason] = name
        if name == nil { await pass() }
    }

    /// When you leave the iPhone app: everything goes now.
    public func leaving() async {
        failed = []
        await pass(all: true)
        do {
            try await engine?.send()
        } catch CloudError.tooLarge {
            halve()
            try? await engine?.send()
        } catch {
            // It stays unsent, and goes the next time.
        }
    }

    public func setOn(_ on: Bool) async {
        try? await database.setCloud(.off, on ? nil : Data([1]))
        await connect()
        if on { await ask() }
    }

    /// Tries again after a full iCloud or an unnamed error.
    public func retry() async {
        full = false
        failed = []
        try? await database.setCloud(.failing, nil)
        await ask()
    }

    /// "Add": these games go into the account that is signed in now.
    public func addToAccount() async {
        guard case .signedIn(let id) = await service.account() else { return }
        do {
            try await database.uploadEverything()
            try await database.setCloud(.account, Data(id.utf8))
        } catch { return }
        await ask()
    }

    /// "Keep on this device only".
    public func keepOnThisDevice() async { await setOn(false) }

    /// "Upload again", after the data was removed from iCloud.
    public func uploadAgain() async {
        do { try await database.uploadEverything() } catch { return }
        full = false
        await ask()
    }

    /// Reads all of iCloud again, after a damaged database was replaced.
    public func fetchEverythingAgain() async {
        await disconnect(forget: true)
        await ask()
    }

    // MARK: The account

    private func connect() async {
        // One at a time, and never skipped: what was asked for last has to be seen.
        let next = Task { [previous = connection] in
            await previous?.value
            await self.connectNow()
        }
        connection = next
        await next.value
    }

    private func connectNow() async {
        do {
            if try await database.cloud(.off) != nil {
                await disconnect(forget: false)
                return set(.off)
            }
            if try await database.cloud(.emptied) != nil {
                await disconnect(forget: false)
                return set(.emptied)
            }
            switch await service.account() {
            case .signedOut:
                await disconnect(forget: true)
                set(.signedOut)
            case .unavailable:
                await disconnect(forget: false)
                set(.unavailable)
            case .unreachable:
                // No network isn't worth a line. But the switch is on, also before the account is known.
                if status == .off { set(.on) }
            case .signedIn(let id):
                // The app syncs only with the account it has synced with before.
                if let kept = try await database.cloud(.account), kept != Data(id.utf8) {
                    await disconnect(forget: true)
                    return set(.otherAccount)
                }
                try await database.setCloud(.account, Data(id.utf8))
                if engine == nil {
                    let made = await service.engine(state: try await database.cloud(.sync), delegate: self)
                    engine = made
                    if try await database.cloud(.zone) == nil { await made.addZone() }
                    // Switched off, or found to be emptied, while the engine was being made.
                    let off = try await database.cloud(.off), emptied = try await database.cloud(.emptied)
                    if off != nil || emptied != nil { return await disconnect(forget: false) }
                    // Apple's own list may have missed the last changes.
                    await pass(all: true)
                }
                await refresh()
            }
        } catch {
            // The database can't be read now. The next tick tries again.
        }
    }

    private func disconnect(forget: Bool) async {
        await engine?.stop()
        engine = nil
        if forget {
            try? await database.setCloud(.sync, nil)
            try? await database.setCloud(.bookmark, nil)
        }
    }

    /// The data is gone from iCloud. Everything stays here, and nothing is uploaded without being asked for.
    private func halt() async {
        await disconnect(forget: true)
        try? await database.setCloud(.zone, nil)
        try? await database.setCloud(.emptied, Data([1]))
        set(.emptied)
    }

    private func set(_ new: SyncStatus) {
        guard new != status else { return }
        status = new
        feed.yield(.status(new))
    }

    private func refresh() async {
        guard engine != nil else { return }
        let since = (try? await database.cloud(.failing)).flatMap { $0 }.flatMap { Double(String(decoding: $0, as: UTF8.self)) }
        let lasting = since.map { now().timeIntervalSince1970 - $0 >= 86400 } ?? false
        set(full ? .full : lasting ? .failing : .on)
    }

    private func noteFailure() async {
        guard (try? await database.cloud(.failing)) == nil else { return }
        try? await database.setCloud(.failing, Data(String(now().timeIntervalSince1970).utf8))
    }

    private func emptyOldDeletions() async {
        emptiedAt = now()
        let off = (try? await database.cloud(.off)).flatMap { $0 } != nil
        try? await database.empty(cloudOff: off)
    }

    // MARK: Receiving

    /// Reads iCloud's database with a bookmark of our own: Apple's engine doesn't fetch without an
    /// announcement, and the Mac mostly gets none (milestone 2).
    private func read() async throws {
        var more = true
        while more {
            let changes = try await service.changes(since: try await database.cloud(.bookmark))
            // It could be read, so this device has seen the zone.
            try await database.setCloud(.zone, Data([1]))
            try await take(changes.records, deleted: changes.deleted)
            try await database.setCloud(.bookmark, changes.bookmark)
            more = changes.more
        }
        // Nothing waits to be sent, so whatever failed before is over.
        if try await database.unsentNames().isEmpty { try await database.setCloud(.failing, nil) }
    }

    private func take(_ records: [CloudRecordData], deleted: [String]) async throws {
        if !records.isEmpty {
            let changes = try await database.receive(records, known: known)
            try await database.setCloud(.zone, Data([1]))
            if !changes.isEmpty { feed.yield(.changes(changes)) }
        }
        // The app never deletes records in iCloud. Ours stays.
        if !deleted.isEmpty { try await database.forgetApplesPart(of: deleted) }
    }

    private func told(_ changes: () async throws -> [CloudChange]) async {
        if let changes = try? await changes(), !changes.isEmpty { feed.yield(.changes(changes)) }
    }

    // MARK: Apple's engine

    public func handle(_ event: CloudEngineEvent) async {
        switch event {
        case .fetched(let records, let deleted):
            do {
                try await take(records, deleted: deleted)
            } catch {
                // No later state is saved, so these come again when the engine starts from the saved one.
                await disconnect(forget: false)
            }
            await pass()
        case .state(let data):
            guard engine != nil else { return }
            try? await database.setCloud(.sync, data)
        case .zoneSaved:
            try? await database.setCloud(.zone, Data([1]))
            // What waited for the zone goes now.
            failed = []
            await pass(all: true)
        case .zoneGone:
            await halt()
        case .sent(let saved, let failures):
            await sent(saved, failures)
        case .accountChanged:
            let kept = (try? await database.cloud(.account)).flatMap { $0 }
            let account = await service.account()
            if case .unreachable = account { return }
            if case .signedIn(let id) = account, kept == Data(id.utf8) { return }
            await disconnect(forget: true)
            await connect()
        }
    }

    private func sent(_ saved: [CloudRecordData], _ failures: [CloudSendFailure]) async {
        for record in saved {
            let name = record.item.name
            try? await database.sent(record.item, edit: edits.removeValue(forKey: name), system: record.system)
            waiting[name] = nil
        }
        if !saved.isEmpty {
            try? await database.setCloud(.zone, Data([1]))
            try? await database.setCloud(.failing, nil)
            full = false
        }
        var again: [String] = [], halved = false, zone = false
        for failure in failures {
            let name = failure.name
            switch failure.why {
            case .conflict(let server):
                do { try await take([server], deleted: []) } catch { continue }
                again.append(name)
            case .missingZone:
                if (try? await database.cloud(.zone)) != nil { return await halt() }
                // Sent again once the zone is made, or at the next question.
                zone = true
                failed.insert(name)
            case .unknownRecord:
                try? await database.forgetApplesPart(of: [name])
                again.append(name)
            case .zoneGone: return await halt()
            case .full: full = true
            case .tooLarge where lastBatch.records > 1:
                if !halved { halve() }
                halved = true
                again.append(name)
            case .tooLarge, .other:
                // A record that's too large by itself would be refused forever.
                failed.insert(name)
                await noteFailure()
            case .retries: break
            }
        }
        if zone { await engine?.addZone() }
        // Changed again while it was on its way: it's still unsent, and goes with the next pass.
        if !again.isEmpty { await engine?.add(again) }
        await pass()
        await refresh()
    }

    private func halve() {
        limit = (max(1, lastBatch.records / 2), max(1, lastBatch.bytes / 2))
    }

    public func batch(of names: [String]) async -> CloudBatch {
        guard !full, let unsent = try? await database.unsentNames() else { return CloudBatch() }
        let wanted = Set(names)
        var batch = CloudBatch(drop: names.filter { name in !unsent.contains { $0.name == name } }), bytes = 0
        for entry in unsent where wanted.contains(entry.name) && !failed.contains(entry.name) {
            guard let next = try? await database.outgoing(entry.name) else { continue }
            if batch.records.count >= limit.records || (!batch.records.isEmpty && bytes + next.item.body.count > limit.bytes) { break }
            bytes += next.item.body.count
            edits[entry.name] = next.edit
            batch.records.append(CloudRecordData(item: next.item, system: next.system))
        }
        if !batch.records.isEmpty { lastBatch = (batch.records.count, bytes) }
        return batch
    }
}
