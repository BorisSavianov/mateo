import Foundation

// What sync needs from iCloud. Apple's side of it is in `AppleCloud`; the tests have a pretend one.

public enum CloudAccount: Sendable, Equatable {
    /// The user ID that iCloud gives this app.
    case signedIn(String)
    case signedOut
    /// Restricted, or iCloud can't say.
    case unavailable
    /// No network, so it can't be told now.
    case unreachable
}

/// Why one record wasn't saved.
public enum CloudFailure: Sendable, Equatable {
    /// iCloud has this version instead.
    case conflict(CloudRecordData)
    case missingZone
    case unknownRecord
    /// The zone was deleted, its data purged or its encryption reset.
    case zoneGone
    case full
    case tooLarge
    /// No network or a busy server: Apple's engine tries again by itself.
    case retries
    case other(String)
}

/// Why a request as a whole failed.
public enum CloudError: Error, Equatable {
    case zoneGone
    /// The bookmark is too old to go on from.
    case expired
    case tooLarge
    case retries
    case other(String)
}

public enum CloudEngineEvent: Sendable, Equatable {
    case fetched([CloudRecordData], deleted: [String])
    /// Comes after the changes it covers.
    case state(Data)
    case zoneSaved
    case zoneGone
    case sent(saved: [CloudRecordData], failed: [CloudSendFailure])
    case accountChanged
}

public struct CloudSendFailure: Sendable, Equatable {
    public var name: String
    public var why: CloudFailure

    public init(name: String, why: CloudFailure) {
        self.name = name
        self.why = why
    }
}

/// What to send now, and what no longer needs sending.
public struct CloudBatch: Sendable {
    public var records: [CloudRecordData]
    public var drop: [String]

    public init(records: [CloudRecordData] = [], drop: [String] = []) {
        self.records = records
        self.drop = drop
    }
}

public struct CloudChanges: Sendable {
    public var records: [CloudRecordData]
    public var deleted: [String]
    public var bookmark: Data
    public var more: Bool

    public init(records: [CloudRecordData], deleted: [String], bookmark: Data, more: Bool) {
        self.records = records
        self.deleted = deleted
        self.bookmark = bookmark
        self.more = more
    }
}

/// The part of iCloud that sync uses.
public protocol CloudService: Sendable {
    func account() async -> CloudAccount
    /// Starts an engine from its saved state. It asks `delegate` what to send and tells it what happened.
    func engine(state: Data?, delegate: any CloudEngineDelegate) async -> any CloudEngine
    /// Asks iCloud itself what has changed since the bookmark. Throws `CloudError`.
    func changes(since bookmark: Data?) async throws -> CloudChanges
}

/// Apple's engine: it decides when to send and fetch.
public protocol CloudEngine: Sendable {
    func add(_ names: [String]) async
    func addZone() async
    /// Sends now. Throws `CloudError`.
    func send() async throws
    /// A stopped engine delivers nothing more.
    func stop() async
}

public protocol CloudEngineDelegate: AnyObject, Sendable {
    func handle(_ event: CloudEngineEvent) async
    func batch(of names: [String]) async -> CloudBatch
}
