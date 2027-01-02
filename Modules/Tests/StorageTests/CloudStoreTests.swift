import Foundation
import GRDB
@testable import Storage
import Testing

extension GameDatabase {
    /// The real layout in memory, which makes thousands of histories quick.
    static func inMemory(deviceID: String, clock: @escaping @Sendable () -> Date) throws -> GameDatabase {
        let queue = try DatabaseQueue()
        var migrator = DatabaseMigrator()
        for step in steps { migrator.registerMigration(step.name) { try step.run($0) } }
        try migrator.migrate(queue)
        try queue.write { try setLocal("device", .string(deviceID), $0) }
        return GameDatabase(pool: queue, deviceID: deviceID, clock: clock)
    }
}

/// A device's database in memory, with a clock of its own.
func memory(_ device: String, _ clock: FakeClock) throws -> GameDatabase {
    try GameDatabase.inMemory(deviceID: device, clock: clock.now)
}

/// What iCloud would hand over: the record as this database holds it.
func stored(_ database: GameDatabase, _ name: String) async throws -> CloudItem {
    let body = try #require(try await database.pool.read { try Data.fetchOne($0, sql: "select body from record where name = ?", arguments: [name]) })
    return CloudItem(name: name, v: try JSON(body)["v"]?.int ?? 1, body: body)
}

private func item(_ name: String, _ json: String, v: Int = 1) -> CloudItem { CloudItem(name: name, v: v, body: Data(json.utf8)) }

private func column(_ database: GameDatabase, _ column: String, _ name: String) async throws -> String? {
    try await database.pool.read { try String.fetchOne($0, sql: "select cast(\(column) as text) from record where name = ?", arguments: [name]) }
}

@Suite struct CloudStoreTests {
    let clock = FakeClock(), otherClock = FakeClock()
    let system = Data("apple".utf8)

    private func pair() throws -> (GameDatabase, GameDatabase) { (try memory("aaaaaaaa", clock), try memory("bbbbbbbb", otherClock)) }

    /// Hands `name` from one database to the other, as saved in iCloud.
    @discardableResult
    private func carry(_ name: String, from: GameDatabase, to: GameDatabase) async throws -> [CloudChange] {
        try await to.receive([CloudRecordData(item: try await stored(from, name), system: system)])
    }

    private func play(_ database: GameDatabase, _ id: String, _ log: String) async throws {
        let count = log.split(separator: " ").count
        try await database.savePlay(of: newGame(id), log: log, left: Array(repeating: 1, count: count), now: [1, 1])
    }

    @Test func aReceivedGameIsListedAndNotSentBack() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        let changes = try await carry("game-x", from: a, to: b)
        #expect(changes == [.game("x", grew: true, deleted: false)])
        #expect(try await b.unfinished().map(\.id) == ["x"])
        #expect(try await b.unsentNames().isEmpty)
        // Apple's part is kept for a game that's still going on.
        #expect(try await column(b, "apple", "game-x") == "apple")
        #expect(try await carry("game-x", from: a, to: b).isEmpty) // the same again changes nothing
    }

    @Test func applesPartIsDroppedOnceNothingCanFollow() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4 1-0:resignation")
        try await carry("game-x", from: a, to: b)
        #expect(try await column(b, "apple", "game-x") == nil)
    }

    @Test func playingOnDifferentlyKeepsBothAndSendsOnlyTheSecond() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        try await play(a, "x", "e2e4 e7e5")
        try await play(b, "x", "e2e4 c7c5")
        let changes = try await carry("game-x", from: a, to: b)
        let second = try #require(changes.compactMap { if case .secondVersion(of: "x", let id) = $0 { id } else { nil } }.first)
        #expect(try await b.game("x")?.log == "e2e4 e7e5")
        #expect(try await b.game(second)?.log == "e2e4 c7c5")
        #expect(try await b.game(second)?.json["of"] == .string("x"))
        #expect(try await b.unsentNames().map(\.name) == ["game-" + second])
        #expect(try await b.unfinished().count == 2)
    }

    /// The board was still showing our own line when the other device's arrived.
    @Test func aMoveAfterTheSplitGoesToTheSecondVersion() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        try await play(a, "x", "e2e4 e7e5")
        try await play(b, "x", "e2e4 c7c5")
        try await carry("game-x", from: a, to: b)
        await #expect(throws: DatabaseProblem.outdated) { try await play(b, "x", "e2e4 c7c5 g1f3") }
        let id = try await b.keepPlaying(newGame("x"), log: "e2e4 c7c5 g1f3", left: [1, 1, 1], now: [1, 1])
        #expect(id != "x")
        #expect(try await b.game(id)?.log == "e2e4 c7c5 g1f3")
        #expect(try await b.game("x")?.log == "e2e4 e7e5")
        #expect(try await b.unfinished().count == 2)
        // The next move lands in the same place.
        #expect(try await b.keepPlaying(newGame("x"), log: "e2e4 c7c5 g1f3 d7d6", left: [1, 1, 1, 1], now: [1, 1]) == id)
    }

    @Test func aMoveBehindTheOtherDeviceIsNotASecondVersion() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        try await play(a, "x", "e2e4 e7e5 g1f3")
        try await carry("game-x", from: a, to: b)
        #expect(try await b.keepPlaying(newGame("x"), log: "e2e4 e7e5", left: [1, 1], now: [1, 1]) == "x")
        #expect(try await b.unfinished().count == 1)
    }

    /// Deleted on the other device while the game was open here: playing on keeps it.
    @Test func playingOnBringsADeletedGameBack() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        clock.set(1_800_000_010)
        try await a.setDeleted("x", true)
        #expect(try await carry("game-x", from: a, to: b) == [.game("x", grew: false, deleted: true)])
        try await play(b, "x", "e2e4 e7e5")
        #expect(try await b.unfinished().map(\.id) == ["x"])
        #expect(try await column(b, "gone", "game-x") == nil)
    }

    /// The other device played differently or further and then deleted it. What is played here is kept in sight.
    @Test(arguments: ["e2e4 c7c5", "e2e4 e7e5 g1f3"]) func aMoveOnAGameDeletedElsewhereIsNotHidden(_ log: String) async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        try await play(a, "x", "e2e4 e7e5")
        clock.set(1_800_000_010)
        try await a.setDeleted("x", true)
        try await carry("game-x", from: a, to: b)
        let count = log.split(separator: " ").count
        let id = try await b.keepPlaying(newGame("x"), log: log, left: Array(repeating: 1, count: count), now: [1, 1])
        #expect(try await b.game(id)?.log == log)
        #expect(try await b.unfinished().map(\.id) == [id])
    }

    @Test func theLaterSettingCountsAndBothAreSent() async throws {
        let (a, b) = try pair()
        try await a.set("pace", .string("instant"))
        try await a.set("new", .object([:]))
        otherClock.set(1_800_000_100)
        try await b.set("resigns", .bool(true))
        try await b.set("pace", .string("natural"))
        #expect(try await carry("settings", from: a, to: b) == [.settings])
        #expect(try await b.setting("pace") == .string("natural"))
        #expect(try await b.setting("resigns") == .bool(true))
        #expect(try await b.setting("new") == .object([:]))
        #expect(try await b.unsentNames().map(\.name) == ["settings"])
    }

    /// A stamp never falls behind one already seen, whatever the device's clock says.
    @Test func aReceivedStampRaisesOurs() async throws {
        let (a, b) = try pair()
        clock.set(1_900_000_000)
        try await a.set("pace", .string("instant"))
        try await carry("settings", from: a, to: b)
        try await b.set("pace", .string("natural"))
        try await carry("settings", from: b, to: a)
        #expect(try await a.setting("pace") == .string("natural"))
    }

    @Test func practiceDaysKeepEveryEntry() async throws {
        let (a, b) = try pair()
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        try await a.addPractice(.object(["t": .string("start"), "r": .int(1000)]), id: "one", at: day)
        let name = try #require(try await a.unsentNames().first?.name)
        #expect(name.hasPrefix("day-aaaaaaaa-2027"))
        try await carry(name, from: a, to: b)
        try await b.addPractice(.object(["t": .string("rating")]), id: "two", at: day)
        #expect(try await b.unsentNames().count == 1)
    }

    @Test func aNewerRecordIsHeldUntilTheAppIsUpdated() async throws {
        let database = try memory("aaaaaaaa", clock)
        try await play(database, "x", "e2e4")
        let ours = try await stored(database, "game-x")
        let newer = item("game-x", #"{"v":3,"id":"x","log":"e2e4 e7e5","new":true}"#, v: 3)
        let other = item("game-y", #"{"v":3,"id":"y","log":"d2d4","kind":"computer","white":{},"black":{},"notes":{},"del":{"on":false,"at":[0,""],"seen":null}}"#, v: 3)
        #expect(try await database.receive([newer, other].map { CloudRecordData(item: $0, system: system) }).isEmpty)
        #expect(try await stored(database, "game-x") == ours)
        #expect(try await database.unsentNames().isEmpty) // neither is sent while it's held
        #expect(try await database.heldCounts() == HeldCounts(newer: 2, unreadable: 0))
        // The updated app reads them.
        try await database.readHeld(known: 3)
        #expect(try await database.heldCounts() == HeldCounts())
        #expect(try await database.game("x")?.log == "e2e4 e7e5")
        #expect(try await database.game("y")?.log == "d2d4")
    }

    @Test func aRecordThatCannotBeReadIsLeftAlone() async throws {
        let database = try memory("aaaaaaaa", clock)
        try await play(database, "x", "e2e4")
        let ours = try await stored(database, "game-x")
        try await database.receive([CloudRecordData(item: item("game-x", "nonsense"), system: system),
                                    CloudRecordData(item: item("settings", #"{"v":1}"#), system: system)])
        #expect(try await stored(database, "game-x") == ours)
        #expect(try await database.heldCounts() == HeldCounts(newer: 0, unreadable: 2))
    }

    @Test func aChangeWhileARecordWasOnItsWayStaysUnsent() async throws {
        let database = try memory("aaaaaaaa", clock)
        try await play(database, "x", "e2e4")
        let outgoing = try await database.outgoing("game-x")
        let first = try #require(outgoing)
        try await play(database, "x", "e2e4 e7e5")
        try await database.sent(first.item, edit: first.edit, system: system)
        #expect(try await database.unsentNames().map(\.name) == ["game-x"])
        let second = try #require(try await database.outgoing("game-x"))
        #expect(second.system == system)
        try await database.sent(second.item, edit: second.edit, system: system)
        #expect(try await database.unsentNames().isEmpty)
        #expect(try await database.outgoing("game-x") == nil)
    }

    @Test func theOrderOfSending() async throws {
        let database = try memory("aaaaaaaa", clock)
        try await play(database, "old", "e2e4 1-0:resignation")
        clock.set(1_800_100_000)
        var new = newGame("new")
        new.set("begun", .string("2028-01-01T10:00:00+00:00"))
        try await database.savePlay(of: new, log: "e2e4 1-0:resignation", left: [1, nil], now: nil)
        try await play(database, "open", "e2e4")
        try await database.addPractice(.object([:]), id: "one", at: Date(timeIntervalSince1970: 1_800_000_000))
        try await database.set("pace", .string("instant"))
        let names = try await database.unsentNames()
        #expect(names.map(\.name).map { $0.hasPrefix("day-") ? "day" : $0 } == ["settings", "game-open", "day", "game-new", "game-old"])
        #expect(names.map(\.waits) == [false, true, false, false, false])
    }

    // MARK: Emptying

    private let month = 30.0 * 86400

    private func deletedGame() async throws -> GameDatabase {
        let database = try memory("aaaaaaaa", clock)
        try await play(database, "x", "e2e4")
        try await database.setDeleted("x", true)
        return database
    }

    @Test func aDeletedGameIsEmptiedAfterThirtyDaysOnceSent() async throws {
        let database = try await deletedGame()
        clock.set(1_800_000_000 + month + 1)
        try await database.empty(cloudOff: false)
        #expect(try await database.game("x")?.log == "e2e4") // not before it has been sent
        let outgoing = try #require(try await database.outgoing("game-x"))
        try await database.sent(outgoing.item, edit: outgoing.edit, system: system)
        try await database.empty(cloudOff: false)
        let body = try JSON(try await stored(database, "game-x").body)
        guard case .object(let all) = body else { Issue.record("no object"); return }
        #expect(all.keys.sorted() == ["del", "gone", "id", "of", "v"])
        #expect(try await database.unsentNames().map(\.name) == ["game-x"]) // emptying is sent like any change
        #expect(try await database.pool.read { try Int.fetchOne($0, sql: "select count(*) from library") } == 0)
    }

    @Test func emptyingWaitsNoShorterAndNotForANewerVersion() async throws {
        let database = try await deletedGame()
        clock.set(1_800_000_000 + month - 10)
        try await database.empty(cloudOff: true)
        #expect(try await database.game("x")?.log == "e2e4")
        try await database.receive([CloudRecordData(item: item("game-x", #"{"v":3}"#, v: 3), system: system)])
        clock.set(1_800_000_000 + month + 1)
        try await database.empty(cloudOff: true)
        #expect(try await database.game("x")?.log == "e2e4")
    }

    /// Each device counts from when it first saw the deletion, by its own clock.
    @Test func theThirtyDaysStartWhereTheDeletionArrives() async throws {
        let a = try await deletedGame()
        otherClock.set(1_800_000_000 + 40 * 86400)
        let b = try memory("bbbbbbbb", otherClock)
        try await carry("game-x", from: a, to: b)
        try await b.empty(cloudOff: true)
        #expect(try await b.game("x")?.log == "e2e4")
    }

    @Test func aGameBroughtBackIsNotEmptiedByAnOlderDeletion() async throws {
        let a = try await deletedGame()
        let outgoing = try #require(try await a.outgoing("game-x"))
        try await a.sent(outgoing.item, edit: outgoing.edit, system: system)
        clock.set(1_800_000_000 + month + 1)
        try await a.empty(cloudOff: false)
        let emptied = try await stored(a, "game-x")
        let b = try memory("bbbbbbbb", otherClock)
        otherClock.set(1_800_000_000 + month + 100)
        try await play(b, "x", "e2e4")
        try await b.setDeleted("x", true)
        try await b.setDeleted("x", false)
        let back = try #require(try await b.outgoing("game-x"))
        try await b.sent(back.item, edit: back.edit, system: system)
        try await b.receive([CloudRecordData(item: emptied, system: system)]) // arrives late
        #expect(try await b.game("x")?.log == "e2e4")
        #expect(try await b.unsentNames().map(\.name) == ["game-x"])
    }

    /// The game was emptied while it was still on the board.
    @Test func aMoveOnAnEmptiedGameBringsItBack() async throws {
        let database = try await deletedGame()
        clock.set(1_800_000_000 + month + 1)
        try await database.empty(cloudOff: true)
        #expect(try await database.keepPlaying(newGame("x"), log: "e2e4 e7e5", left: [1, 1], now: [1, 1]) == "x")
        #expect(try await database.game("x")?.log == "e2e4 e7e5")
        #expect(try await database.unfinished().map(\.id) == ["x"])
    }

    @Test func uploadingAgainSendsEverythingAfresh() async throws {
        let (a, b) = try pair()
        try await play(a, "x", "e2e4")
        try await carry("game-x", from: a, to: b)
        try await b.setCloud(.sync, Data([1]))
        try await b.setCloud(.bookmark, Data([2]))
        try await b.uploadEverything()
        #expect(try await b.unsentNames().map(\.name) == ["game-x"])
        #expect(try await column(b, "apple", "game-x") == nil)
        #expect(try await b.cloud(.sync) == nil)
        #expect(try await b.cloud(.bookmark) == nil)
    }
}
