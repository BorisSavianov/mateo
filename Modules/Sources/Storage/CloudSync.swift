import CloudKit
import Foundation

public enum CloudEvent: Sendable, Equatable {
    /// Another device's version arrived.
    case received(CloudItem)
    /// Our save was refused because iCloud has this version. Merge and save again if it differs.
    case conflict(CloudItem)
    /// iCloud has this version now.
    case saved(CloudItem)
    /// Something for the log: what Apple's engine is doing.
    case note(String)
}

/// Sends and receives items in the private database through Apple's CKSyncEngine. Apple's part decides
/// when to send and fetch.
///
/// Only make one where the build has the iCloud permissions: without them, naming a container closes the app.
public actor CloudSync: CKSyncEngineDelegate {
    public nonisolated let events: AsyncStream<CloudEvent>
    private let feed: AsyncStream<CloudEvent>.Continuation
    private let container: CKContainer
    private let zone: CKRecordZone.ID
    private let url: URL
    private var file: SyncFile
    private var engine: CKSyncEngine?

    public init(container: String, zone: String, file url: URL) {
        self.container = CKContainer(identifier: container)
        self.zone = CKRecordZone.ID(zoneName: zone)
        self.url = url
        file = SyncFile.read(url)
        (events, feed) = AsyncStream.makeStream()
    }

    public func start() {
        guard engine == nil else { return }
        let state = file.state.flatMap { try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) }
        let engine = CKSyncEngine(CKSyncEngine.Configuration(database: container.privateCloudDatabase, stateSerialization: state, delegate: self))
        self.engine = engine
        if !file.zoneMade { engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zone))]) }
        // Apple's own list may have missed the last ones.
        engine.state.add(pendingRecordZoneChanges: file.pending.keys.map { .saveRecord(id($0)) })
    }

    public func account() async -> String {
        do {
            return switch try await container.accountStatus() {
            case .available: "signed in"
            case .noAccount: "not signed in"
            case .restricted: "restricted"
            case .temporarilyUnavailable: "temporarily unavailable"
            default: "unknown"
            }
        } catch {
            return "\(error.localizedDescription)"
        }
    }

    public func save(_ item: CloudItem) {
        file.pending[item.name] = item
        keep()
        engine?.state.add(pendingRecordZoneChanges: [.saveRecord(id(item.name))])
    }

    /// Asks iCloud's database itself instead of waiting for it to announce a change. Apple's engine only goes
    /// to the server after an announcement, even when told to fetch, and announcements can come late or not
    /// at all (measured in milestone 2). So this reads with a bookmark of its own.
    public func fetch() async throws {
        var since = file.bookmark.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0) }
        var more = true
        while more {
            let changes = try await container.privateCloudDatabase.recordZoneChanges(inZoneWith: zone, since: since)
            for change in changes.modificationResultsByID.values { take(try change.get().record) }
            since = changes.changeToken
            file.bookmark = try NSKeyedArchiver.archivedData(withRootObject: changes.changeToken, requiringSecureCoding: true)
            keep()
            more = changes.moreComing
        }
    }

    /// Sends now instead of when Apple's engine chooses.
    public func send() async throws { try await engine?.sendChanges() }

    /// Removes the zone and everything in it, for the trial records.
    public func deleteZone() async throws {
        engine = nil
        _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [], deleting: [zone])
        file = SyncFile()
        keep()
    }

    private func id(_ name: String) -> CKRecord.ID { CKRecord.ID(recordName: name, zoneID: zone) }

    private func keep() {
        do { try file.write(url) } catch { feed.yield(.note("could not save the sync state: \(error.localizedDescription)")) }
    }

    public func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let update):
            file.state = try? JSONEncoder().encode(update.stateSerialization)
            keep()
        case .accountChange(let change):
            feed.yield(.note("account changed: \(change.changeType)"))
        case .fetchedRecordZoneChanges(let changes):
            for record in changes.modifications.map(\.record) where record.recordID.zoneID == zone { take(record) }
        case .fetchedDatabaseChanges(let changes):
            if changes.deletions.contains(where: { $0.zoneID == zone }) {
                file.system = [:]
                file.zoneMade = false
                keep()
                feed.yield(.note("the zone was deleted in iCloud"))
            }
        case .sentDatabaseChanges(let sent):
            if sent.savedZones.contains(where: { $0.zoneID == zone }) {
                file.zoneMade = true
                keep()
            }
            for failed in sent.failedZoneSaves { feed.yield(.note("zone not saved: \(failed.error.localizedDescription)")) }
        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords { saved(record, syncEngine) }
            for failed in sent.failedRecordSaves { refused(failed.record, failed.error, syncEngine) }
        case .willFetchChanges: feed.yield(.note("fetch begins"))
        case .didFetchChanges: feed.yield(.note("fetch ends"))
        case .willSendChanges: feed.yield(.note("send begins"))
        case .didSendChanges: feed.yield(.note("send ends"))
        default: break
        }
    }

    /// A version from iCloud, whether Apple's engine brought it or `fetch()` did. The same one can come twice.
    private func take(_ record: CKRecord) {
        guard let item = CloudRecords.item(from: record) else { return }
        file.fetched(item.name, system: CloudRecords.system(of: record))
        keep()
        feed.yield(.received(item))
    }

    private func saved(_ record: CKRecord, _ engine: CKSyncEngine) {
        guard let item = CloudRecords.item(from: record) else { return }
        file.system[item.name] = CloudRecords.system(of: record)
        if file.pending[item.name] == item {
            file.pending[item.name] = nil
        } else if file.pending[item.name] != nil {
            engine.state.add(pendingRecordZoneChanges: [.saveRecord(record.recordID)]) // changed while it was on its way
        }
        keep()
        feed.yield(.saved(item))
    }

    private func refused(_ record: CKRecord, _ error: CKError, _ engine: CKSyncEngine) {
        let name = record.recordID.recordName
        switch SendFailure(error) {
        case .conflict(let server):
            guard let theirs = CloudRecords.item(from: server) else { return }
            file.system[name] = CloudRecords.system(of: server)
            file.pending[name] = nil // the app saves the merged version again
            feed.yield(.conflict(theirs))
        case .missingZone:
            file.system[name] = nil
            engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zone))])
            engine.state.add(pendingRecordZoneChanges: [.saveRecord(record.recordID)])
        case .unknownRecord:
            file.system[name] = nil
            engine.state.add(pendingRecordZoneChanges: [.saveRecord(record.recordID)])
        case .full: feed.yield(.note("iCloud storage is full"))
        case .appleRetries: feed.yield(.note("not sent yet: \(error.localizedDescription)"))
        case .other: feed.yield(.note("not sent: \(error.localizedDescription)"))
        }
        keep()
    }

    public func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let changes = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        let records = Dictionary(uniqueKeysWithValues: file.pending.values.map {
            (id($0.name), CloudRecords.record(for: $0, zone: zone, system: file.system[$0.name]))
        })
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: changes) { recordID in
            if let record = records[recordID] { return record }
            syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(recordID)])
            return nil
        }
    }
}
