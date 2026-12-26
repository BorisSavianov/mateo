import CloudKit
import Foundation

/// One thing that syncs: its record name, the lowest format an app must know to read it, and its contents.
public struct CloudItem: Sendable, Equatable, Codable {
    public var name: String
    public var v: Int
    public var body: Data

    public init(name: String, v: Int = 1, body: Data) {
        self.name = name
        self.v = v
        self.body = body
    }
}

/// The layout in iCloud. It becomes permanent, so it is one general record type: `Item`, a plain number
/// `v`, and `body`, encrypted data.
enum CloudRecords {
    static let type = "Item"

    /// `system` is Apple's part of the record as iCloud last had it, without which a save is refused.
    static func record(for item: CloudItem, zone: CKRecordZone.ID, system: Data?) -> CKRecord {
        let id = CKRecord.ID(recordName: item.name, zoneID: zone)
        let kept = system.flatMap(decode)
        let record = kept?.recordID == id ? kept! : CKRecord(recordType: type, recordID: id)
        record["v"] = item.v
        record.encryptedValues["body"] = item.body
        return record
    }

    static func item(from record: CKRecord) -> CloudItem? {
        guard record.recordType == type, let v = record["v"] as? Int, let body = record.encryptedValues["body"] as? Data else { return nil }
        return CloudItem(name: record.recordID.recordName, v: v, body: body)
    }

    static func system(of record: CKRecord) -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }

    private static func decode(_ system: Data) -> CKRecord? {
        guard let coder = try? NSKeyedUnarchiver(forReadingFrom: system) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }
}

/// What a refused save calls for.
enum SendFailure: Equatable {
    case conflict(CKRecord)
    case missingZone
    case unknownRecord
    case full
    /// No network or a busy server: Apple's engine tries again by itself.
    case appleRetries
    case other

    init(_ error: CKError) {
        switch error.code {
        case .serverRecordChanged: self = error.serverRecord.map(SendFailure.conflict) ?? .other
        case .zoneNotFound: self = .missingZone
        case .unknownItem: self = .unknownRecord
        case .quotaExceeded: self = .full
        case .networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited, .zoneBusy: self = .appleRetries
        default: self = .other
        }
    }
}

/// Everything that has to survive a restart, written in one piece so that the parts can't drift apart.
struct SyncFile: Codable, Equatable {
    /// How far this device has read iCloud's changes.
    var state: Data?
    /// Apple's part of each record.
    var system: [String: Data] = [:]
    /// What iCloud doesn't have yet.
    var pending: [String: CloudItem] = [:]
    var zoneMade = false
    /// How far `fetch()` has read on its own, apart from Apple's engine.
    var bookmark: Data?

    /// Notes the version iCloud has of a record. While a change of ours waits, the version it was made from
    /// is kept, so that iCloud refuses the save and the two are merged.
    mutating func fetched(_ name: String, system: Data) {
        if pending[name] == nil { self.system[name] = system }
    }

    static func read(_ url: URL) -> SyncFile {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(SyncFile.self, from: $0) } ?? SyncFile()
    }

    func write(_ url: URL) throws {
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
