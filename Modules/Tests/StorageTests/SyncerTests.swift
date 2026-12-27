import CloudKit
import Foundation
import GRDB
@testable import Storage
import Synchronization
import Testing

/// One device: its database, its connection to the pretend iCloud and its clock.
struct Device {
    let database: GameDatabase
    let service: PretendService
    let syncer: Syncer
    let clock: FakeClock

    init(_ id: String, _ cloud: PretendCloud, clock: FakeClock = FakeClock(), known: Int = 1) throws {
        self.clock = clock
        database = try memory(id, clock)
        service = PretendService(cloud)
        syncer = Syncer(database: database, service: service, known: known, now: clock.now)
    }

    /// Everything goes out and comes in.
    func sync() async throws {
        await syncer.ask()
        await syncer.leaving()
        await syncer.ask()
        await syncer.leaving()
    }

    func play(_ id: String, _ log: String) async throws {
        let count = log.split(separator: " ").count
        try await database.savePlay(of: newGame(id), log: log, left: Array(repeating: 1, count: count), now: [1, 1])
    }

    func log(_ id: String) async throws -> String? { try await database.game(id)?.log }
    var unsent: [String] { get async throws { try await database.unsentNames().map(\.name) } }
    var status: SyncStatus { get async { await syncer.status } }

    func later(_ seconds: Double) { clock.set(clock.now().timeIntervalSince1970 + seconds) }
}

@Suite struct SyncerTests {
    let cloud = PretendCloud()

    private func two() async throws -> (Device, Device) {
        let a = try Device("aaaaaaaa", cloud), b = try Device("bbbbbbbb", cloud)
        await a.syncer.start()
        await b.syncer.start()
        return (a, b)
    }

    @Test func aGameGoesFromOneDeviceToTheOther() async throws {
        let (a, b) = try await two()
        #expect(await a.status == .on)
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.sync()
        try await b.sync()
        #expect(try await b.log("x") == "e2e4 1-0:resignation")
        #expect(try await a.unsent.isEmpty)
        #expect(try await b.unsent.isEmpty)
    }

    @Test func whatWasPlayedBeforeSyncIsUploaded() async throws {
        let a = try Device("aaaaaaaa", cloud)
        try await a.play("x", "e2e4")
        try await a.database.set("pace", .string("instant"))
        await a.syncer.start()
        try await a.service.engine?.send()
        #expect(Set(cloud.records.keys) == ["game-x", "settings"])
    }

    @Test func aGameStillGoingOnWaitsAMinute() async throws {
        let (a, _) = try await two()
        try await a.play("x", "e2e4")
        await a.syncer.pass()
        #expect(a.service.engine?.pending == [])
        a.later(59)
        await a.syncer.pass()
        #expect(a.service.engine?.pending == [])
        a.later(1)
        await a.syncer.pass()
        #expect(a.service.engine?.pending == ["game-x"])
    }

    @Test func leavingSendsEverythingAtOnce() async throws {
        let (a, _) = try await two()
        try await a.play("x", "e2e4")
        await a.syncer.leaving()
        #expect(cloud.records["game-x"] != nil)
        #expect(try await a.unsent.isEmpty)
    }

    @Test func aFinishedGameAndASettingGoAtOnce() async throws {
        let (a, _) = try await two()
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.database.set("pace", .string("instant"))
        await a.syncer.pass()
        #expect(a.service.engine?.pending == ["settings", "game-x"])
    }

    @Test func newChangesAreNoticedByThemselves() async throws {
        let (a, _) = try await two()
        let watching = Task { await a.syncer.watch() }
        defer { watching.cancel() }
        try await a.database.set("pace", .string("instant"))
        for _ in 0..<200 where a.service.engine?.pending != ["settings"] { try await Task.sleep(for: .milliseconds(10)) }
        #expect(a.service.engine?.pending == ["settings"])
    }

    @Test func iCloudIsAskedEveryThirtySeconds() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4")
        await a.syncer.leaving()
        b.later(29)
        await b.syncer.tick()
        #expect(try await b.log("x") == nil)
        b.later(1)
        await b.syncer.tick()
        #expect(try await b.log("x") == "e2e4")
    }

    @Test func bothPlayingOnKeepsBothOnBothDevices() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4")
        try await a.sync()
        try await b.sync()
        try await a.play("x", "e2e4 e7e5")
        try await b.play("x", "e2e4 c7c5")
        await a.syncer.leaving()
        await b.syncer.leaving()
        for _ in 0..<2 {
            try await a.sync()
            try await b.sync()
        }
        #expect(cloud.records.count == 2)
        #expect(try await a.log("x") == "e2e4 e7e5")
        #expect(try await b.log("x") == "e2e4 e7e5")
        #expect(try await a.database.unfinished().count == 2)
        #expect(try await b.database.unfinished().count == 2)
    }

    @Test func aRefusedSaveIsMergedAndSentAgain() async throws {
        let (a, b) = try await two()
        try await a.database.set("pace", .string("instant"))
        try await b.database.set("resigns", .bool(true))
        await a.syncer.leaving()
        await b.syncer.leaving() // without having asked first
        #expect(try await a.database.setting("resigns") == nil)
        try await a.sync()
        for device in [a, b] {
            #expect(try await device.database.setting("pace") == .string("instant"))
            #expect(try await device.database.setting("resigns") == .bool(true))
            #expect(try await device.unsent.isEmpty)
        }
    }

    @Test func theGameOnTheLinkWaitsUntilItsLetGo() async throws {
        let (a, _) = try await two()
        await a.syncer.hold("x", for: .link)
        await a.syncer.hold("z", for: .review)
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.play("y", "e2e4 1-0:resignation")
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(cloud.records["game-x"] == nil && cloud.records["game-y"] != nil)
        #expect(try await a.unsent == ["game-x"])
        await a.syncer.hold(nil, for: .link)
        try await a.service.engine?.send()
        #expect(cloud.records["game-x"] != nil)
    }

    @Test func aLostAnswerDoesNoHarm() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4 1-0:resignation")
        a.service.faults.loseAnswer = true
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(cloud.records["game-x"] != nil)
        #expect(try await a.unsent == ["game-x"])
        // The app is closed and started again.
        a.service.faults.loseAnswer = false
        let again = Syncer(database: a.database, service: a.service, now: a.clock.now)
        await again.start()
        try await a.service.engine?.send()
        #expect(try await a.unsent.isEmpty)
        try await b.sync()
        #expect(try await b.log("x") == "e2e4 1-0:resignation")
    }

    @Test func aFailedReceiveIsFetchedAgain() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4")
        await a.syncer.leaving()
        // No room on b.
        try await b.database.pool.writeWithoutTransaction {
            try $0.execute(sql: "create trigger full before insert on record begin select raise(abort, 'full'); end")
        }
        await b.service.engine?.fetch()
        #expect(try await b.database.cloud(.sync) == nil) // no later state
        try await b.database.pool.writeWithoutTransaction { try $0.execute(sql: "drop trigger full") }
        await b.syncer.tick()
        await b.service.engine?.fetch()
        #expect(try await b.log("x") == "e2e4")
        #expect(try await b.database.cloud(.sync) != nil)
    }

    @Test func aChangeDuringSendingIsSentToo() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        let database = a.database
        a.service.state.withLock { $0.meanwhile = { try? await database.set("pace", .string("natural")) } }
        await a.syncer.pass()
        await a.service.engine?.run()
        #expect(try await a.unsent == ["settings"])
        a.service.state.withLock { $0.meanwhile = nil }
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(try await a.unsent.isEmpty)
    }

    @Test func aBatchThatIsTooLargeIsHalved() async throws {
        let (a, _) = try await two()
        for number in 0..<8 { try await a.play("\(number)", "e2e4 1-0:resignation") }
        a.service.faults.largestBatch = 2
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(a.service.batches.map(\.count).prefix(3) == [8, 4, 2])
        #expect(cloud.records.count == 8)
    }

    @Test func aBatchHoldsAtMostAMegabyteAndAHalf() async throws {
        let (a, _) = try await two()
        let long = JSON.string(String(repeating: "x", count: 600_000))
        for number in 0..<5 {
            try await a.play("\(number)", "e2e4 1-0:resignation")
            try await a.database.change("\(number)") { game, _ in game.set("extra", long) }
        }
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(a.service.batches.map(\.count) == [2, 2, 1])
    }

    @Test func aFullICloudIsSaidAndTriedAgainWhenAsked() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        a.service.faults.refuse = .full
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(await a.status == .full)
        #expect(try await a.unsent == ["settings"])
        // Not by itself, every half minute.
        a.service.faults.refuse = nil
        a.later(31)
        await a.syncer.tick()
        try await a.service.engine?.send()
        #expect(await a.status == .full)
        await a.syncer.retry()
        try await a.service.engine?.send()
        #expect(await a.status == .on)
        #expect(try await a.unsent.isEmpty)
    }

    @Test func otherErrorsSayNotSyncingAfterADay() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        a.service.faults.refuse = .other("odd")
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(await a.status == .on)
        a.later(86_400)
        await a.syncer.tick()
        try await a.service.engine?.send()
        #expect(await a.status == .failing)
        a.service.faults.refuse = nil
        a.later(31)
        await a.syncer.tick()
        try await a.service.engine?.send()
        #expect(await a.status == .on)
    }

    @Test func noNetworkIsNotAnError() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        a.service.faults.offline = true
        a.later(86_400 * 2)
        await a.syncer.tick()
        a.later(86_400 * 2)
        await a.syncer.tick()
        #expect(await a.status == .on)
    }

    @Test func aRecordICloudForgotIsSentAnew() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        try await a.sync()
        cloud.deleteZone() // and made again, so only the record is unknown
        cloud.makeZone()
        try await a.database.set("pace", .string("natural"))
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(cloud.records["settings"] != nil)
        #expect(try await a.unsent.isEmpty)
    }

    @Test func aRecordThatIsTooLargeByItselfIsNotTriedOverAndOver() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        a.service.faults.largestBatch = 0
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(a.service.batches.count == 1)
        #expect(try await a.unsent == ["settings"])
        a.later(86_400)
        await a.syncer.tick()
        try await a.service.engine?.send()
        #expect(await a.status == .failing)
    }

    @Test func aZoneThatCannotBeMadeIsNotTriedOverAndOver() async throws {
        let (a, _) = try await two()
        a.service.faults.refuseZone = true
        try await a.database.set("pace", .string("instant"))
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(a.service.batches.count == 1)
        a.service.faults.refuseZone = false
        a.later(31)
        await a.syncer.tick()
        try await a.service.engine?.send()
        #expect(try await a.unsent.isEmpty)
    }

    @Test func noNetworkForTheAccountIsNotWorthALine() async throws {
        let (a, _) = try await two()
        let engine = a.service.engine
        a.service.sign(.unreachable)
        a.later(31)
        await a.syncer.tick()
        #expect(await a.status == .on)
        #expect(engine?.isStopped == false)
        // An account change that can't be looked into yet doesn't throw anything away.
        try await a.database.setCloud(.bookmark, Data([1]))
        await a.syncer.handle(.accountChanged)
        #expect(try await a.database.cloud(.bookmark) == Data([1]))
        #expect(engine?.isStopped == false)
        // The same when the app starts without a network.
        let again = Syncer(database: a.database, service: a.service, now: a.clock.now)
        await again.start()
        #expect(await again.status == .on)
    }

    @Test func switchingOffWhileItConnectsStaysOff() async throws {
        let a = try Device("aaaaaaaa", cloud)
        a.service.faults.slowAccount = .milliseconds(100)
        let asking = Task { await a.syncer.ask() }
        try await Task.sleep(for: .milliseconds(20))
        await a.syncer.setOn(false)
        await asking.value
        #expect(await a.status == .off)
        #expect(a.service.engine?.isStopped != false)
    }

    // MARK: The zone

    @Test func aZoneThatWasReadOnceIsNotMadeAgain() async throws {
        let a = try Device("aaaaaaaa", cloud)
        await a.syncer.start()
        cloud.makeZone() // by the other device, still empty
        await a.syncer.ask()
        cloud.deleteZone()
        await a.syncer.ask()
        #expect(await a.status == .emptied)
    }

    @Test func deletedDataStopsSyncingAndKeepsEverything() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.sync()
        try await b.sync()
        await b.service.engine?.fetch()
        cloud.deleteZone()
        await a.syncer.ask()
        await b.service.engine?.fetch() // whichever way it's noticed
        #expect(await a.status == .emptied)
        #expect(await b.status == .emptied)
        #expect(try await b.log("x") == "e2e4 1-0:resignation")
        #expect(!cloud.hasZone)
        // Nothing is uploaded without being asked for, also not after a restart.
        let again = Syncer(database: a.database, service: a.service, now: a.clock.now)
        await again.start()
        a.later(100)
        await again.tick()
        #expect(await again.status == .emptied)
        #expect(!cloud.hasZone)
        await again.uploadAgain()
        try await a.service.engine?.send()
        #expect(await again.status == .on)
        #expect(cloud.records["game-x"] != nil)
        // The other device is asked too, and then holds the same.
        await b.syncer.uploadAgain()
        try await b.sync()
        #expect(try await b.unsent.isEmpty)
    }

    @Test func aZoneMissingOnSendingIsOnlyMadeIfNeverSeen() async throws {
        let (a, _) = try await two()
        try await a.database.set("pace", .string("instant"))
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(cloud.hasZone)
        cloud.deleteZone()
        try await a.database.set("pace", .string("natural"))
        await a.syncer.pass()
        try await a.service.engine?.send()
        #expect(await a.status == .emptied)
        #expect(!cloud.hasZone)
    }

    // MARK: The account

    @Test func signingOutStopsSyncingAndKeepsEverything() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4")
        try await a.sync()
        try await b.sync()
        b.service.sign(.signedOut)
        await b.service.engine?.run()
        await b.syncer.handle(.accountChanged)
        #expect(await b.status == .signedOut)
        #expect(try await b.log("x") == "e2e4")
        try await b.play("x", "e2e4 e7e5")
        b.service.sign(.signedIn("me"))
        b.later(31)
        await b.syncer.tick()
        await b.syncer.leaving()
        #expect(await b.status == .on)
        try await a.sync()
        #expect(try await a.log("x") == "e2e4 e7e5")
    }

    @Test func anotherAccountIsAskedAbout() async throws {
        let (a, _) = try await two()
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.sync()
        let other = PretendCloud()
        let moved = PretendService(other)
        moved.sign(.signedIn("somebody else"))
        let syncer = Syncer(database: a.database, service: moved, now: a.clock.now)
        await syncer.start()
        #expect(await syncer.status == .otherAccount)
        #expect(moved.engine == nil && other.records.isEmpty)
        await syncer.addToAccount()
        try await moved.engine?.send()
        #expect(await syncer.status == .on)
        #expect(other.records["game-x"] != nil)
    }

    @Test func keepingTheGamesHereTurnsTheSwitchOff() async throws {
        let (a, _) = try await two()
        a.service.sign(.signedIn("somebody else"))
        await a.syncer.handle(.accountChanged)
        #expect(await a.status == .otherAccount)
        await a.syncer.keepOnThisDevice()
        #expect(await a.status == .off)
        a.service.sign(.signedIn("me"))
        await a.syncer.setOn(true)
        #expect(await a.status == .on)
    }

    @Test func theSwitchStopsEverythingAndChangesWait() async throws {
        let (a, b) = try await two()
        await a.syncer.setOn(false)
        try await a.database.set("pace", .string("instant"))
        await a.syncer.leaving()
        a.later(100)
        await a.syncer.tick()
        #expect(await a.status == .off)
        #expect(cloud.records.isEmpty)
        #expect(try await a.unsent == ["settings"])
        await a.syncer.setOn(true)
        try await a.service.engine?.send()
        try await b.sync()
        #expect(try await b.database.setting("pace") == .string("instant"))
    }

    @Test func aReplacedDatabaseGetsEverythingBack() async throws {
        let (a, _) = try await two()
        try await a.play("x", "e2e4 1-0:resignation")
        try await a.database.set("pace", .string("instant"))
        try await a.sync()
        let fresh = try Device("cccccccc", cloud)
        await fresh.syncer.start()
        #expect(try await fresh.log("x") == "e2e4 1-0:resignation")
        // And a restored copy, which has an old bookmark.
        try await fresh.database.pool.write { try $0.execute(sql: "delete from record; delete from library") }
        await fresh.syncer.ask()
        #expect(try await fresh.log("x") == nil)
        await fresh.syncer.fetchEverythingAgain()
        #expect(try await fresh.log("x") == "e2e4 1-0:resignation")
    }

    @Test func whatArrivesIsToldToTheScreens() async throws {
        let (a, b) = try await two()
        try await a.play("x", "e2e4")
        await a.syncer.leaving()
        await b.syncer.ask()
        var updates = b.syncer.updates.makeAsyncIterator()
        #expect(await updates.next() == .status(.on))
        #expect(await updates.next() == .changes([.game("x", grew: true, deleted: false)]))
    }
}

/// What Apple reports, in our words.
@Suite struct AppleCloudTests {
    @Test func errorsFollowTheirRows() {
        #expect(AppleCloud.failure(CKError(.userDeletedZone)) == .zoneGone)
        #expect(AppleCloud.failure(CKError(.limitExceeded)) == .tooLarge)
        #expect(AppleCloud.failure(CKError(.quotaExceeded)) == .full)
        #expect(AppleCloud.failure(CKError(.zoneNotFound)) == .missingZone)
        #expect(AppleCloud.problem(CKError(.zoneNotFound)) == .zoneGone)
        #expect(AppleCloud.problem(CKError(.changeTokenExpired)) == .expired)
        #expect(AppleCloud.problem(CKError(.networkUnavailable)) == .retries)
    }

    @Test func aRecordKeepsApplesPart() throws {
        let record = CloudRecords.record(for: CloudItem(name: "game-1", body: Data("{}".utf8)), zone: CKRecordZone.ID(zoneName: "chess"), system: nil)
        let data = try #require(AppleCloud.data(record))
        #expect(data.item.name == "game-1" && data.system != nil)
    }
}
