import Foundation
@testable import Storage
import Synchronization

/// iCloud as Apple documents it: a save is refused unless it was made from the current version. It can lose
/// answers, lose its zone and change accounts when a test says so.
final class PretendCloud: Sendable {
    struct Record {
        var tag: Int
        var item: CloudItem
    }

    struct State {
        var records: [String: Record] = [:]
        var sequence = 0
        /// Goes up when the zone is deleted.
        var generation = 0
        var zone = false
    }

    private let state = Mutex(State())

    var records: [String: CloudItem] { state.withLock { $0.records.mapValues(\.item) } }
    var hasZone: Bool { state.withLock(\.zone) }
    var generation: Int { state.withLock(\.generation) }
    var sequence: Int { state.withLock(\.sequence) }

    func makeZone() { state.withLock { $0.zone = true } }

    func deleteZone() {
        state.withLock {
            $0.records = [:]
            $0.zone = false
            $0.generation += 1
        }
    }

    private static func system(_ tag: Int) -> Data { Data(String(tag).utf8) }
    private static func tag(_ system: Data?) -> Int? { system.flatMap { Int(String(decoding: $0, as: UTF8.self)) } }

    func save(_ record: CloudRecordData) -> (saved: CloudRecordData?, failure: CloudFailure?) {
        state.withLock { state in
            guard state.zone else { return (nil, .missingZone) }
            let name = record.item.name
            if let current = state.records[name], current.tag != Self.tag(record.system) {
                return (nil, .conflict(CloudRecordData(item: current.item, system: Self.system(current.tag))))
            }
            if state.records[name] == nil, record.system != nil { return (nil, .unknownRecord) }
            state.sequence += 1
            state.records[name] = Record(tag: state.sequence, item: record.item)
            return (CloudRecordData(item: record.item, system: Self.system(state.sequence)), nil)
        }
    }

    /// Changes after `since`, oldest first, with the position after each.
    func changes(since: Int) -> [(record: CloudRecordData, position: Int)] {
        state.withLock { state in
            state.records.values.filter { $0.tag > since }.sorted { $0.tag < $1.tag }
                .map { (CloudRecordData(item: $0.item, system: Self.system($0.tag)), $0.tag) }
        }
    }
}

/// What a test wants to go wrong on one device.
struct Faults: Sendable {
    /// Saves reach iCloud, and the answer is lost with the engine.
    var loseAnswer = false
    /// The engine stops partway through what it fetched, without saving how far it got.
    var interruptFetch: Int?
    /// Refuse saves as if iCloud were full, or for no reason anybody can name.
    var refuse: CloudFailure?
    /// Refuse batches larger than this.
    var largestBatch: Int?
    var offline = false
    /// The zone can't be made.
    var refuseZone = false
    /// How long iCloud takes to say who is signed in.
    var slowAccount: Duration?
}

/// One device's view of the pretend iCloud.
final class PretendService: CloudService {
    let cloud: PretendCloud
    struct State {
        var account = CloudAccount.signedIn("me")
        var faults = Faults()
        var engine: PretendEngine?
        /// Sizes of the batches sent.
        var batches: [[String]] = []
        /// What a test does while records are on their way.
        var meanwhile: (@Sendable () async -> Void)?
    }
    let state = Mutex(State())

    init(_ cloud: PretendCloud) { self.cloud = cloud }

    var engine: PretendEngine? { state.withLock(\.engine) }
    var faults: Faults {
        get { state.withLock(\.faults) }
        set { state.withLock { $0.faults = newValue } }
    }
    var batches: [[String]] { state.withLock(\.batches) }

    func sign(_ account: CloudAccount) { state.withLock { $0.account = account } }

    func account() async -> CloudAccount {
        if let wait = faults.slowAccount { try? await Task.sleep(for: wait) }
        return state.withLock(\.account)
    }

    func engine(state saved: Data?, delegate: any CloudEngineDelegate) async -> any CloudEngine {
        let engine = PretendEngine(self, saved: saved, delegate: delegate)
        state.withLock { $0.engine = engine }
        return engine
    }

    /// The bookmark and the engine's state both say which zone they belong to, and how far they read.
    static func position(_ data: Data?) -> (generation: Int, sequence: Int)? {
        guard let parts = data.map({ String(decoding: $0, as: UTF8.self).split(separator: " ") }), parts.count == 2,
              let generation = Int(parts[0]), let sequence = Int(parts[1]) else { return nil }
        return (generation, sequence)
    }

    static func position(_ generation: Int, _ sequence: Int) -> Data { Data("\(generation) \(sequence)".utf8) }

    func changes(since bookmark: Data?) async throws -> CloudChanges {
        if faults.offline { throw CloudError.retries }
        guard cloud.hasZone else { throw CloudError.zoneGone }
        let kept = Self.position(bookmark)
        if let kept, kept.generation != cloud.generation { throw CloudError.expired }
        let changes = cloud.changes(since: kept?.sequence ?? 0)
        return CloudChanges(records: changes.map(\.record), deleted: [],
                            bookmark: Self.position(cloud.generation, changes.last?.position ?? kept?.sequence ?? 0), more: false)
    }
}

/// Apple's engine, moved by the test instead of by itself.
final class PretendEngine: CloudEngine {
    private let service: PretendService
    struct State {
        var pending: [String] = []
        var wantsZone = false
        var generation: Int?
        var read = 0
        var stopped = false
        weak var delegate: (any CloudEngineDelegate)?
    }
    private let state: Mutex<State>

    init(_ service: PretendService, saved: Data?, delegate: any CloudEngineDelegate) {
        self.service = service
        var start = State()
        start.delegate = delegate
        if let position = PretendService.position(saved) { (start.generation, start.read) = position }
        state = Mutex(start)
    }

    private var delegate: (any CloudEngineDelegate)? { state.withLock { $0.stopped ? nil : $0.delegate } }
    var pending: [String] { state.withLock(\.pending) }
    var isStopped: Bool { state.withLock(\.stopped) }

    func add(_ names: [String]) async {
        state.withLock { state in
            for name in names where !state.pending.contains(name) { state.pending.append(name) }
        }
    }

    func addZone() async { state.withLock { $0.wantsZone = true } }
    func stop() async { state.withLock { $0.stopped = true } }

    /// The engine hears of changes and hands them over.
    func fetch() async {
        let cloud = service.cloud
        guard let delegate, !service.faults.offline else { return }
        let (generation, read) = state.withLock { ($0.generation, $0.read) }
        if let generation, generation != cloud.generation {
            state.withLock { ($0.generation, $0.read) = (cloud.generation, 0) }
            return await delegate.handle(.zoneGone)
        }
        let changes = cloud.changes(since: read)
        let interrupted = service.faults.interruptFetch
        let some = interrupted.map { Array(changes.prefix($0)) } ?? changes
        if !some.isEmpty { await delegate.handle(.fetched(some.map(\.record), deleted: [])) }
        guard interrupted == nil, let delegate = self.delegate else { return await stop() }
        let position = changes.last?.position ?? read
        state.withLock { ($0.generation, $0.read) = (cloud.generation, position) }
        await delegate.handle(.state(PretendService.position(cloud.generation, position)))
    }

    /// Sends one batch, as the engine does when it chooses to, of the `names` or of all that are pending.
    /// False if there was nothing to send.
    @discardableResult
    func run(only chosen: [String]? = nil) async -> Bool {
        let cloud = service.cloud
        guard let delegate, !service.faults.offline else { return false }
        if state.withLock({ let wanted = $0.wantsZone; $0.wantsZone = false; return wanted }), !service.faults.refuseZone {
            cloud.makeZone()
            await delegate.handle(.zoneSaved)
        }
        let names = chosen ?? pending
        guard !names.isEmpty, let delegate = self.delegate else { return false }
        let batch = await delegate.batch(of: names)
        state.withLock { $0.pending.removeAll { batch.drop.contains($0) } }
        guard !batch.records.isEmpty else { return false }
        service.state.withLock { $0.batches.append(batch.records.map(\.item.name)) }
        var saved: [CloudRecordData] = [], failed: [CloudSendFailure] = []
        let faults = service.faults
        for record in batch.records {
            state.withLock { $0.pending.removeAll { $0 == record.item.name } }
            if let largest = faults.largestBatch, batch.records.count > largest {
                failed.append(CloudSendFailure(name: record.item.name, why: .tooLarge))
                continue
            }
            if let refuse = faults.refuse {
                failed.append(CloudSendFailure(name: record.item.name, why: refuse))
                continue
            }
            let answer = cloud.save(record)
            if let record = answer.saved { saved.append(record) }
            if let why = answer.failure { failed.append(CloudSendFailure(name: record.item.name, why: why)) }
        }
        if let meanwhile = service.state.withLock(\.meanwhile) { await meanwhile() }
        if faults.loseAnswer {
            await stop()
            return true
        }
        // Like Apple's engine, it remembers from now on which zone it has been working with.
        if !saved.isEmpty, state.withLock({ $0.generation == nil }) {
            let generation = cloud.generation
            state.withLock { $0.generation = generation }
            await self.delegate?.handle(.state(PretendService.position(generation, 0)))
        }
        await self.delegate?.handle(.sent(saved: saved, failed: failed))
        return true
    }

    func send() async throws {
        for _ in 0..<1000 {
            guard await run() else { return }
        }
    }
}
