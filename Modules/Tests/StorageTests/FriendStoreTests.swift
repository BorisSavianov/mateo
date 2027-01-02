import Foundation
@testable import Storage
import Testing

/// A game with a friend, as it's kept: a record that 1.0 holds back.
@Suite struct FriendStoreTests {
    let folder = Folder(), second = Folder(), clock = FakeClock()

    func open(_ folder: Folder) async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now)
    }

    /// As the guest saves it: you are Black.
    static func record(log: String, left: String) throws -> GameRecord {
        try GameRecord(Data("""
        {"v":2,"id":"f0f0","of":null,"kind":"friend","begun":"2027-01-05T19:42:10+02:00","start":null,\
        "white":{"friend":"host"},"black":{"friend":"guest"},"clock":null,"log":"\(log)","left":\(left),"now":null,\
        "aids":[],"played":[0,""],"notes":{"you":["b",[0,""]]},"del":{"on":false,"at":[0,""],"seen":null}}
        """.utf8))
    }

    @Test func aGameBrokenOffIsInGamesAndNotOfferedToContinue() async throws {
        let database = try await open(folder)
        try await database.saveLinked(Self.record(log: "e2e4 e7e5", left: "[null,null]"))
        let line = try #require(try await database.libraryGame("f0f0"))
        #expect(line.kind == .friend && line.you == .black && line.result == nil)
        #expect(line.white == "Your friend" && line.black == "You")
        #expect(try await database.unfinished().isEmpty)
        #expect(try await database.linkedGames().isEmpty)
    }

    @Test func itGrowsWithTheGameAndExports() async throws {
        let database = try await open(folder)
        try await database.saveLinked(Self.record(log: "f2f3", left: "[null]"))
        try await database.saveLinked(Self.record(log: "f2f3 e7e5 g2g4 d8h4 0-1:checkmate", left: "[null,null,null,null,null]"))
        #expect(try await database.game("f0f0")?.log.hasSuffix("checkmate") == true)
        let pgn = String(decoding: try await database.exportPGN(["f0f0"]).data, as: UTF8.self)
        #expect(pgn.contains(#"[White "Your friend"]"#) && pgn.contains(#"[Black "You"]"#) && pgn.contains("Qh4#"))
        try await database.removeLinked("f0f0")
        #expect(try await database.game("f0f0") == nil)
    }

    /// 1.0 knows format 1 only. It keeps the record aside, never sends it and never changes it, and reads it
    /// once it's updated.
    @Test func anOlderVersionHoldsItBackUntouched() async throws {
        let mine = try await open(folder)
        try await mine.saveLinked(Self.record(log: "e2e4", left: "[null]"))
        let body = try await mine.read { try GameDatabase.body("game-f0f0", $0)!.data }
        let other = try await open(second)
        let sent = [CloudRecordData(item: CloudItem(name: "game-f0f0", v: 2, body: body), system: Data())]
        #expect(try await other.receive(sent, known: 1).isEmpty)
        #expect(try await other.libraryGame("f0f0") == nil)
        #expect(try await other.unsentNames().contains { $0.name == "game-f0f0" } == false)
        #expect(try await other.heldCounts(known: 1).newer == 1)
        #expect(try await other.readHeld(known: 2).count == 1)
        #expect(try await other.game("f0f0")?.json == JSON(body))
    }

    @Test func otherGamesAreStillWrittenInTheFirstFormat() async throws {
        let database = try await open(folder)
        try await database.savePlay(of: newGame("a"), log: "e2e4", left: [1], now: [1, 1])
        #expect(try await database.game("a")?.json["v"] == .int(1))
    }
}
