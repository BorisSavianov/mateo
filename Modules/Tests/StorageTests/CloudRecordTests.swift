import CloudKit
import Foundation
import Testing
@testable import Storage

/// What iCloud is given: one record type, a plain format number and one encrypted field.
@Suite struct CloudRecordTests {
    private let zone = CKRecordZone.ID(zoneName: "trial")
    private let item = CloudItem(name: "game-1", v: 1, body: Data(#"{"v":1}"#.utf8))

    @Test func theRecordHasTheLayoutThatWillBePermanent() {
        let record = CloudRecords.record(for: item, zone: zone, system: nil)
        #expect(record.recordType == "Item")
        #expect(record.recordID.recordName == "game-1" && record.recordID.zoneID == zone)
        #expect(record["v"] as? Int == 1)
        #expect(record.encryptedValues["body"] as? Data == item.body)
        #expect(record["body"] == nil) // encrypted only
        #expect(Set(record.allKeys()).subtracting(record.encryptedValues.allKeys()) == ["v"])
        #expect(record.encryptedValues.allKeys() == ["body"])
    }

    @Test func aRecordBecomesTheSameItemAgain() {
        #expect(CloudRecords.item(from: CloudRecords.record(for: item, zone: zone, system: nil)) == item)
        #expect(CloudRecords.item(from: CKRecord(recordType: "Other")) == nil)
    }

    @Test func applesPartOfARecordIsKeptForTheNextSave() {
        let first = CloudRecords.record(for: item, zone: zone, system: nil)
        var changed = item
        changed.body = Data("2".utf8)
        let next = CloudRecords.record(for: changed, zone: zone, system: CloudRecords.system(of: first))
        #expect(next.recordID == first.recordID && next.recordType == "Item")
        #expect(next.encryptedValues["body"] as? Data == changed.body)
        // Apple's part of another record isn't used for this one.
        changed.name = "game-2"
        #expect(CloudRecords.record(for: changed, zone: zone, system: CloudRecords.system(of: first)).recordID.recordName == "game-2")
    }
}

/// What to do when iCloud refuses a save (data reference, section 7).
@Suite struct SendFailureTests {
    private func error(_ code: CKError.Code, server: CKRecord? = nil) -> CKError {
        CKError(code, userInfo: server.map { [CKRecordChangedErrorServerRecordKey: $0] } ?? [:])
    }

    @Test func aChangedRecordIsMergedWithTheServersVersion() {
        let server = CKRecord(recordType: "Item")
        #expect(SendFailure(error(.serverRecordChanged, server: server)) == .conflict(server))
    }

    @Test func theRestFollowTheirRows() {
        #expect(SendFailure(error(.zoneNotFound)) == .missingZone)
        #expect(SendFailure(error(.unknownItem)) == .unknownRecord)
        #expect(SendFailure(error(.quotaExceeded)) == .full)
        for code in [CKError.Code.networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited, .zoneBusy] {
            #expect(SendFailure(error(code)) == .appleRetries)
        }
        #expect(SendFailure(error(.invalidArguments)) == .other)
    }
}

/// What must survive a restart, saved together.
@Suite struct SyncFileTests {
    @Test func whatIsSavedIsReadBack() throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(SyncFile.read(url) == SyncFile())
        var file = SyncFile()
        file.pending["game-1"] = CloudItem(name: "game-1", v: 1, body: Data([1, 2]))
        file.system["game-1"] = Data([3])
        try file.write(url)
        #expect(SyncFile.read(url) == file)
    }

    @Test func aFetchedVersionIsRemembered() {
        var file = SyncFile()
        file.fetched("game", system: Data([1]))
        #expect(file.system["game"] == Data([1]))
    }

    /// Ours, still waiting, must keep the version it was made from, so that iCloud refuses it and the two
    /// are merged instead of ours overwriting theirs.
    @Test func aWaitingChangeKeepsTheVersionItWasMadeFrom() {
        var file = SyncFile()
        file.fetched("game", system: Data([1]))
        file.pending["game"] = CloudItem(name: "game", body: Data("ours".utf8))
        file.fetched("game", system: Data([2]))
        #expect(file.system["game"] == Data([1]))
    }
}
