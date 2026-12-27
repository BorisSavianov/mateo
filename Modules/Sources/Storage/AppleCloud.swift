import CloudKit
import Foundation

/// iCloud itself: the private database through Apple's CKSyncEngine. This is the thin part that the tests
/// can't run, so it decides nothing.
///
/// Only make one where the build has the iCloud permissions: without them, naming a container closes the app.
public final class AppleCloud: CloudService {
    private let container: CKContainer
    private let zone: CKRecordZone.ID

    public init(container: String, zone: String = "chess") {
        self.container = CKContainer(identifier: container)
        self.zone = CKRecordZone.ID(zoneName: zone)
    }

    public func account() async -> CloudAccount {
        do {
            switch try await container.accountStatus() {
            case .available: return .signedIn(try await container.userRecordID().recordName)
            case .noAccount: return .signedOut
            default: return .unavailable
            }
        } catch let error as CKError where Self.problem(error) == .retries {
            return .unreachable
        } catch {
            return .unavailable
        }
    }

    public func engine(state: Data?, delegate: any CloudEngineDelegate) async -> any CloudEngine {
        let engine = AppleEngine(zone: zone, delegate: delegate)
        await engine.start(container.privateCloudDatabase, state: state)
        return engine
    }

    public func changes(since bookmark: Data?) async throws -> CloudChanges {
        let token = bookmark.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0) }
        do {
            let changes = try await container.privateCloudDatabase.recordZoneChanges(inZoneWith: zone, since: token)
            let records = try changes.modificationResultsByID.values.compactMap { Self.data(try $0.get().record) }
            return CloudChanges(records: records, deleted: changes.deletions.map(\.recordID.recordName),
                                bookmark: try NSKeyedArchiver.archivedData(withRootObject: changes.changeToken, requiringSecureCoding: true),
                                more: changes.moreComing)
        } catch let error as CKError {
            throw Self.problem(error)
        }
    }

    static func data(_ record: CKRecord) -> CloudRecordData? {
        CloudRecords.item(from: record).map { CloudRecordData(item: $0, system: CloudRecords.system(of: record)) }
    }

    static func problem(_ error: CKError) -> CloudError {
        switch error.code {
        case .zoneNotFound, .userDeletedZone: .zoneGone
        case .changeTokenExpired: .expired
        case .limitExceeded: .tooLarge
        case .networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited, .zoneBusy: .retries
        default: .other(error.localizedDescription)
        }
    }

    static func failure(_ error: CKError) -> CloudFailure {
        if error.code == .userDeletedZone { return .zoneGone }
        if error.code == .limitExceeded { return .tooLarge }
        return switch SendFailure(error) {
        case .conflict(let server): data(server).map(CloudFailure.conflict) ?? .other(error.localizedDescription)
        case .missingZone: .missingZone
        case .unknownRecord: .unknownRecord
        case .full: .full
        case .appleRetries: .retries
        case .other: .other(error.localizedDescription)
        }
    }
}

/// One run of Apple's engine, from the state it was given until it's stopped.
private actor AppleEngine: CloudEngine, CKSyncEngineDelegate {
    private let zone: CKRecordZone.ID
    private weak var delegate: (any CloudEngineDelegate)?
    private var engine: CKSyncEngine?

    init(zone: CKRecordZone.ID, delegate: any CloudEngineDelegate) {
        self.zone = zone
        self.delegate = delegate
    }

    func start(_ database: CKDatabase, state: Data?) {
        let saved = state.flatMap { try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) }
        engine = CKSyncEngine(CKSyncEngine.Configuration(database: database, stateSerialization: saved, delegate: self))
    }

    func add(_ names: [String]) {
        engine?.state.add(pendingRecordZoneChanges: names.map { .saveRecord(id($0)) })
    }

    func addZone() {
        engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zone))])
    }

    func send() async throws {
        do { try await engine?.sendChanges() } catch let error as CKError { throw AppleCloud.problem(error) }
    }

    func stop() {
        // Not waited for: this may be called while the engine is waiting for us.
        if let engine { Task { await engine.cancelOperations() } }
        engine = nil
        delegate = nil
    }

    private func id(_ name: String) -> CKRecord.ID { CKRecord.ID(recordName: name, zoneID: zone) }

    private static func isFull(_ error: CKError) -> Bool { AppleCloud.failure(error) == .full }

    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        guard syncEngine === engine, let delegate else { return }
        switch event {
        case .stateUpdate(let update):
            if let data = try? JSONEncoder().encode(update.stateSerialization) { await delegate.handle(.state(data)) }
        case .accountChange:
            await delegate.handle(.accountChanged)
        case .fetchedRecordZoneChanges(let changes):
            let records = changes.modifications.map(\.record).filter { $0.recordID.zoneID == zone }.compactMap(AppleCloud.data)
            let deleted = changes.deletions.map(\.recordID).filter { $0.zoneID == zone }.map(\.recordName)
            await delegate.handle(.fetched(records, deleted: deleted))
        case .fetchedDatabaseChanges(let changes):
            if changes.deletions.contains(where: { $0.zoneID == zone }) { await delegate.handle(.zoneGone) }
        case .sentDatabaseChanges(let sent):
            if sent.savedZones.contains(where: { $0.zoneID == zone }) { await delegate.handle(.zoneSaved) }
            // A full iCloud can already stop the zone. The other reasons come back with the records.
            let full = sent.failedZoneSaves.contains { Self.isFull($0.error) }
            if full { await delegate.handle(.sent(saved: [], failed: [CloudSendFailure(name: "", why: .full)])) }
        case .sentRecordZoneChanges(let sent):
            await delegate.handle(.sent(
                saved: sent.savedRecords.compactMap(AppleCloud.data),
                failed: sent.failedRecordSaves.map { CloudSendFailure(name: $0.record.recordID.recordName, why: AppleCloud.failure($0.error)) }))
        default: break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                   syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        guard syncEngine === engine, let delegate else { return nil }
        let names = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }.compactMap {
            if case .saveRecord(let id) = $0 { id.recordName } else { nil }
        }
        guard !names.isEmpty else { return nil }
        let batch = await delegate.batch(of: names)
        syncEngine.state.remove(pendingRecordZoneChanges: batch.drop.map { .saveRecord(id($0)) })
        guard !batch.records.isEmpty else { return nil }
        let records = batch.records.map { CloudRecords.record(for: $0.item, zone: zone, system: $0.system) }
        return CKSyncEngine.RecordZoneChangeBatch(recordsToSave: records, recordIDsToDelete: [], atomicByZone: false)
    }
}
