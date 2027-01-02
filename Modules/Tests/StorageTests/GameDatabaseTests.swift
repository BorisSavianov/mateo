import ChessCore
import Foundation
import GRDB
@testable import Storage
import Synchronization
import Testing

/// A folder of its own for each test, removed afterwards.
final class Folder: Sendable {
    let url = FileManager.default.temporaryDirectory.appending(path: "mateo-\(UUID().uuidString)")
    init() { try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: url) }
    var file: URL { url.appending(path: GameDatabase.fileName) }
    var names: [String] { try! FileManager.default.contentsOfDirectory(atPath: url.path).sorted() }
}

final class FakeClock: Sendable {
    let time: Mutex<Date>
    init(_ seconds: Double = 1_800_000_000) { time = Mutex(Date(timeIntervalSince1970: seconds)) }
    var now: @Sendable () -> Date { { self.time.withLock { $0 } } }
    func set(_ seconds: Double) { time.withLock { $0 = Date(timeIntervalSince1970: seconds) } }
}

/// Closes the database with everything in the one file. SQLite otherwise leaves the latest changes beside it.
func close(_ database: inout GameDatabase?) throws {
    _ = try database!.pool.writeWithoutTransaction { try $0.checkpoint(.truncate) }
    try database!.pool.close()
    database = nil
}

func newGame(_ id: String, clock: String? = "600+0", human: Side = .white) -> GameRecord {
    .againstComputer(id: id, begun: Date(timeIntervalSince1970: 1_800_000_000), clock: clock, human: human,
                     computer: ComputerPlayer(setting: 1067, label: 1000))
}

/// GitHub's shared machine is slower than any Mac the limits were set for, so they're checked on real ones.
let isSharedMachine = ProcessInfo.processInfo.environment["CI"] != nil

@Suite struct GameDatabaseTests {
    let folder = Folder(), clock = FakeClock()

    func open(_ kept: String? = nil) async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: kept, clock: clock.now)
    }

    @Test func aGameComesBackAsItWasSaved() async throws {
        var database: GameDatabase? = try await open()
        let device = database!.deviceID
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [600_000], now: [600_000, 599_000])
        try await database!.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [600_000, 598_000], now: [600_000, 598_000])
        database = nil
        let again = try await open(device)
        let game = try #require(try await again.game("a"))
        #expect(game.log == "e2e4 e7e5")
        #expect(game.left == [600_000, 598_000])
        #expect(game.now == [600_000, 598_000])
        #expect(game.computer?.setting == 1067)
        #expect(again.deviceID == device)
        #expect(try await again.game("b") == nil)
    }

    @Test func unfinishedGamesComeLatestFirst() async throws {
        let database = try await open()
        for (second, id) in ["a", "b", "c"].enumerated() {
            clock.set(1_800_000_000 + Double(second))
            try await database.savePlay(of: newGame(id), log: "e2e4", left: [1], now: [1, 1])
        }
        clock.set(1_800_000_100)
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: [1, 1])
        try await database.savePlay(of: newGame("b"), log: "e2e4 0-1:resignation", left: [1, nil], now: [1, 1])
        let games = try await database.unfinished()
        #expect(games.map(\.id) == ["a", "c"])
        #expect(games[0].halfMoves == 2)
        #expect(try await database.unfinishedGames().map(\.id) == ["a", "c"])
        #expect(games[0].white == "You" && games[0].black == "Computer (about 1000)")
    }

    /// The number of events when each hint was shown (data reference, section 3).
    @Test func hintsAreKeptWithTheGame() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil, aids: [])
        #expect(try await database.game("a")?.hasAids == false)
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil, aids: [1])
        #expect(try await database.game("a")?.aids == [1])
        // The other device may know of hints this one doesn't. They're never lost.
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: nil, aids: [2])
        #expect(try await database.game("a")?.aids == [1, 2])
    }

    @Test func aLongerLogIsNeverReplaced() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5 g1f3", left: [1, 1, 1], now: [1, 1])
        for log in ["e2e4 e7e5", "e2e4 c7c5 g1f3 b8c6", "e2e4 e7e5 g1f"] {
            await #expect(throws: DatabaseProblem.outdated) {
                try await database.savePlay(of: newGame("a"), log: log, left: log.split(separator: " ").map { _ in 1 }, now: [1, 1])
            }
        }
        #expect(try await database.game("a")?.log == "e2e4 e7e5 g1f3")
        // Only the clocks have moved on.
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5 g1f3", left: [1, 1, 1], now: [5, 6])
        #expect(try await database.game("a")?.now == [5, 6])
    }

    @Test func stampsAlwaysGrow() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        let first = try #require(try await database.game("a")).played
        clock.set(1_700_000_000) // the device's clock was put back
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: nil)
        let second = try #require(try await database.game("a")).played
        #expect(first == Stamp(milliseconds: 1_800_000_000_000, device: database.deviceID))
        #expect(second == Stamp(milliseconds: 1_800_000_000_001, device: database.deviceID))
        #expect(first < second)
    }

    @Test func everyChangeIsMarkedAsUnsent() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: nil)
        let row = try await database.pool.read { try String.fetchOne($0, sql: "select name || ' ' || kind || ' ' || unsent || ' ' || edit from record") }
        #expect(row == "game-a 1 1 2")
    }

    @Test func startingAgainPutsTheOldGameAway() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a", human: .black), log: "e2e4", left: [1], now: nil)
        let next = try #require(try await database.startAgain("a", newID: "b", begun: Date(timeIntervalSince1970: 1_800_000_500)))
        #expect(next.id == "b" && next.log.isEmpty && next.you == .black && next.computer == newGame("a").computer && next.clock == "600+0")
        #expect(try await database.unfinished().isEmpty)
        let old = try #require(try await database.game("a"))
        #expect(old.isDeleted)
        #expect(old.json["del"]?["seen"] == .string(old.seen))
        #expect(try await database.game("b") == nil) // not before its first move
        try await database.setDeleted("a", false)
        #expect(try await database.unfinished().map(\.id) == ["a"])
    }

    @Test func onlyFairFinishedGamesCount() async throws {
        let database = try await open()
        let end = " 1-0:resignation"
        try await database.savePlay(of: newGame("fair"), log: "e2e4" + end, left: [1, nil], now: nil)
        try await database.savePlay(of: newGame("open"), log: "e2e4", left: [1], now: nil)
        try await database.savePlay(of: newGame("back"), log: "e2e4 <1 d2d4" + end, left: [1, nil, 1, nil], now: nil)
        var stockfish = newGame("stockfish")
        stockfish.set("black", .object(["engine": .string("stockfish-19")]))
        try await database.savePlay(of: stockfish, log: "e2e4" + end, left: [1, nil], now: nil)
        var hint = newGame("hint")
        hint.set("aids", .array([.int(0)]))
        try await database.savePlay(of: hint, log: "e2e4" + end, left: [1, nil], now: nil)
        try await database.savePlay(of: newGame("deleted"), log: "e2e4" + end, left: [1, nil], now: nil)
        try await database.setDeleted("deleted", true)
        #expect(try await database.pool.read { try String.fetchAll($0, sql: "select id from library where counted = 1") } == ["fair"])
    }

    @Test func settingsHaveDefaultsAndSurvive() async throws {
        var database: GameDatabase? = try await open()
        let device = database!.deviceID
        #expect(try await database!.setting("pace") == nil)
        try await database!.set("pace", .string("instant"))
        try await database!.setLocal("haptics", .bool(false))
        database = nil
        let again = try await open(device)
        #expect(try await again.setting("pace") == .string("instant"))
        #expect(try await again.local("haptics") == .bool(false))
        let body = try await again.pool.read { try Data.fetchOne($0, sql: "select body from record where name = 'settings'")! }
        #expect(try JSON(body).text == #"{"e":{"pace":["instant",[1800000000000,"\#(device)"]]},"v":1}"#)
    }

    @Test func aDatabaseFromAnotherDevicesBackupGetsANewDeviceID() async throws {
        var database: GameDatabase? = try await open("aaaaaaaa")
        let first = database!.deviceID
        #expect(first != "aaaaaaaa") // the app was deleted and installed again
        #expect(first.count == 8 && first.allSatisfy { "abcdefghijklmnopqrstuvwxyz234567".contains($0) })
        database = nil
        database = try await open(first)
        #expect(database!.deviceID == first)
        database = nil
        let other = try await open(nil).deviceID
        #expect(other != first)
        #expect(try await open(other).deviceID == other)
    }

    @Test func withoutAKeychainTheIDInsideCounts() async throws {
        let first = try await open().deviceID
        #expect(try await GameDatabase.open(in: folder.url, keptDeviceID: nil, hasKeychain: false).deviceID == first)
    }

    @Test func listsAreRebuiltWhenTheAppWorksThemOutDifferently() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try await database.pool.write {
            try $0.execute(sql: "update library set white = 'old'; update state set value = '0' where key = 'derived'")
        }
        try database.pool.close()
        #expect(try await open(database.deviceID).unfinished().first?.white == "You")
    }

    @Test func searchFindsPlayersAndResults() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4 0-1:resignation", left: [1, nil], now: nil)
        try await database.savePlay(of: newGame("b"), log: "e2e4 1-0:time", left: [1, nil], now: nil)
        let find = { (words: String) in
            try await database.pool.read { try String.fetchAll($0, sql: "select id from search where words match ? order by id", arguments: [words]) }
        }
        #expect(try await find("lost") == ["a"])
        #expect(try await find("\"white won\" computer") == ["b"])
        try await database.setDeleted("a", true)
        #expect(try await find("lost") == ["a"]) // still in Recently Deleted
    }
}

@Suite struct DatabaseTroubleTests {
    let folder = Folder()

    func open(_ steps: [DatabaseStep] = GameDatabase.steps) async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, steps: steps)
    }

    @Test func aFullDeviceStopsTheSaveAndNothingElse() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try await database.pool.writeWithoutTransaction {
            let pages = try Int.fetchOne($0, sql: "pragma page_count")!
            try $0.execute(sql: "pragma max_page_count = \(pages)")
        }
        let long = Array(repeating: "g1f3 g8f6 f3g1 f6g8", count: 3000).joined(separator: " ")
        await #expect(throws: DatabaseProblem.full) {
            try await database.savePlay(of: newGame("a"), log: "e2e4 " + long, left: Array(repeating: 1, count: 12_001), now: nil)
        }
        #expect(try await database.game("a")?.log == "e2e4")
        try await database.pool.writeWithoutTransaction { try $0.execute(sql: "pragma max_page_count = 1000000") }
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: nil)
        #expect(try await database.game("a")?.log == "e2e4 e7e5")
    }

    @Test func aDamagedFileIsReportedAndSetAside() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try close(&database)
        let noise = Data((0..<20_000).map { _ in UInt8.random(in: 0...255) })
        try noise.write(to: folder.file)
        await #expect(throws: DatabaseProblem.damaged) { _ = try await open() }
        #expect(try Data(contentsOf: folder.file) == noise) // nothing was changed
        #expect(GameDatabase.lastCopy(in: folder.url) == nil)
        let aside = try GameDatabase.setAside(in: folder.url)
        #expect(try Data(contentsOf: aside.appending(path: GameDatabase.fileName)) == noise)
        #expect(try await open().unfinished().isEmpty)
    }

    /// A backup may bring back only the main file. SQLite can't open that one for reading alone.
    @Test func theMainFileAloneOpensToo() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try close(&database)
        for ending in ["-wal", "-shm"] { try? FileManager.default.removeItem(at: URL(filePath: folder.file.path + ending)) }
        #expect(try await open().game("a")?.log == "e2e4")
    }

    @Test func damageInTheMiddleIsNoticedWhenItIsRead() async throws {
        var database: GameDatabase? = try await open()
        for number in 0..<300 { try await database!.savePlay(of: newGame("\(number)"), log: "e2e4 e7e5 g1f3", left: [1, 1, 1], now: nil) }
        try close(&database)
        var data = try Data(contentsOf: folder.file)
        for index in stride(from: 4096 * 12, to: data.count - 4096, by: 1) { data[index] = 0xA5 }
        try data.write(to: folder.file)
        await #expect(throws: DatabaseProblem.damaged) {
            let database = try await open()
            for number in 0..<300 { _ = try await database.game("\(number)") }
        }
    }

    @Test func aFileThatCannotBeOpenedIsNeitherDamagedNorEmpty() async throws {
        let database = try await open()
        try database.pool.close()
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder.file.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: folder.file.path) }
        await #expect(throws: DatabaseProblem.unavailable) { _ = try await open() }
    }

    static let second = DatabaseStep(name: "2") { try $0.execute(sql: "create table later (x integer)") }

    @Test func aNewLayoutKeepsACopyOfTheOldOne() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        database = nil
        #expect(GameDatabase.lastCopy(in: folder.url) == nil)
        try Data("half".utf8).write(to: folder.url.appending(path: "copy.tmp"))
        database = try await open(GameDatabase.steps + [Self.second])
        #expect(try await database!.game("a") != nil)
        let copy = try #require(GameDatabase.lastCopy(in: folder.url))
        #expect(copy.lastPathComponent == "Games version 1.sqlite")
        #expect(!folder.names.contains("copy.tmp"))
        // The copy still has the old layout and the game.
        let old = try DatabaseQueue(path: copy.path)
        #expect(try await old.read { try Int.fetchOne($0, sql: "select count(*) from record") } == 1)
        #expect(try await old.read { try !$0.tableExists("later") })
    }

    @Test func aStepThatFailsPutsTheCopyBack() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        database = nil
        let broken = DatabaseStep(name: "3") { try $0.execute(sql: "delete from record; insert into nowhere values (1)") }
        await #expect(throws: DatabaseProblem.updateFailed) { _ = try await open(GameDatabase.steps + [Self.second, broken]) }
        let again = try await open()
        #expect(try await again.game("a")?.log == "e2e4")
        #expect(try await again.pool.read { try !$0.tableExists("later") })
    }

    /// After a failed update an older app may play on. The next failure must not bring back the older copy.
    @Test func aSecondFailedUpdateKeepsWhatWasPlayedInBetween() async throws {
        let broken = DatabaseStep(name: "2") { try $0.execute(sql: "insert into nowhere values (1)") }
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try close(&database)
        await #expect(throws: DatabaseProblem.updateFailed) { _ = try await open(GameDatabase.steps + [broken]) }
        database = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4 e7e5", left: [1, 1], now: nil)
        try close(&database)
        await #expect(throws: DatabaseProblem.updateFailed) { _ = try await open(GameDatabase.steps + [broken]) }
        #expect(try await open().game("a")?.log == "e2e4 e7e5")
    }

    @Test func withoutRoomForACopyNothingChanges() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        try close(&database)
        // No new file can be made here.
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.url.path) }
        await #expect(throws: DatabaseProblem.self) { _ = try await open(GameDatabase.steps + [Self.second]) }
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.url.path)
        let again = try await open()
        #expect(try await again.game("a")?.log == "e2e4")
        #expect(try await again.pool.read { try !$0.tableExists("later") })
    }

    @Test func aDatabaseOfANewerAppIsLeftAlone() async throws {
        var database: GameDatabase? = try await open(GameDatabase.steps + [Self.second])
        try close(&database)
        let before = try Data(contentsOf: folder.file)
        await #expect(throws: DatabaseProblem.newer) { _ = try await open() }
        #expect(try Data(contentsOf: folder.file) == before)
    }

    @Test func theLastCopyCanTakeTheDamagedFilesPlace() async throws {
        var database: GameDatabase? = try await open()
        try await database!.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: nil)
        database = nil
        database = try await open(GameDatabase.steps + [Self.second])
        try close(&database)
        try Data("not a database, but long enough to be looked at".utf8).write(to: folder.file)
        _ = try GameDatabase.setAside(in: folder.url)
        try GameDatabase.useLastCopy(in: folder.url)
        #expect(try await open(GameDatabase.steps + [Self.second]).game("a")?.log == "e2e4")
        #expect(GameDatabase.lastCopy(in: folder.url) != nil)
    }

    @Test func savingIsFast() async throws {
        let database = try await open()
        var times: [Duration] = [], log = "e2e4", left: [Int?] = [1]
        for number in 0..<600 {
            log += number.isMultiple(of: 2) ? " g8f6" : " f6g8"
            left.append(500_000)
            let (text, clocks) = (log, left)
            times.append(try await ContinuousClock().measure { try await database.savePlay(of: newGame("a"), log: text, left: clocks, now: [1, 2]) })
        }
        times.sort()
        print("600 saves: median \(times[300]), worst \(times[599])")
        #expect(isSharedMachine || times[300] < .milliseconds(5))
    }
}

#if os(macOS)
@Suite struct ForcedCloseTests {
    /// The program sits beside the test bundle.
    static let program = Bundle(for: Folder.self).bundleURL.deletingLastPathComponent().appending(path: "SaveUntilKilled")

    @Test(.timeLimit(.minutes(3))) func noForcedCloseLosesASavedMove() async throws {
        let total = try await withThrowingTaskGroup(of: Int.self) { group in
            for lane in 0..<4 { group.addTask { try await Self.closeByForce(50, lane: lane) } }
            return try await group.reduce(0, +)
        }
        print("200 forced closes, \(total) saved events checked")
        #expect(total > 200)
    }

    static func closeByForce(_ times: Int, lane: Int) async throws -> Int {
        var checked = 0
        for _ in 0..<times {
            let folder = Folder(), process = Process(), said = folder.url.appending(path: "said.txt")
            try Data().write(to: said)
            process.executableURL = program
            process.arguments = [folder.url.path]
            process.standardOutput = try FileHandle(forWritingTo: said)
            let (ended, end) = AsyncStream<Void>.makeStream()
            process.terminationHandler = { _ in end.finish() }
            try process.run()
            // Wait for the first save, then a random moment.
            while try Data(contentsOf: said).isEmpty { try await Task.sleep(for: .milliseconds(1)) }
            try await Task.sleep(for: .microseconds(Int.random(in: 0...30_000)))
            kill(process.processIdentifier, SIGKILL)
            for await _ in ended {}
            let text = try Data(contentsOf: said)
            let told = String(decoding: text, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false).dropLast().last.flatMap { Int($0) } ?? 0
            let database = try await GameDatabase.open(in: folder.url, keptDeviceID: nil)
            let game = try #require(try await database.game("0123456789abcdef0123456789abcdef"))
            let events = game.log.split(separator: " ")
            try #require(events.count == told || events.count == told + 1, "told \(told), found \(events.count)")
            try #require(game.left.count == events.count)
            // The list agrees with the record, and the log is a game.
            try #require(try await database.unfinished().first?.halfMoves == game.halfMoves)
            var board = Game()
            for event in events {
                if event == "<2" {
                    let line = board.moves.dropLast(2)
                    board = Game()
                    for move in line { try board.play(move) }
                } else {
                    try board.play(try #require(Move(uci: event)))
                }
            }
            checked += told
        }
        return checked
    }
}
#endif
