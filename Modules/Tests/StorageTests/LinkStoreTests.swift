import Foundation
@testable import Storage
import Testing

/// Games between your devices, as the link keeps them.
@Suite struct LinkStoreTests {
    let folder = Folder(), clock = FakeClock()

    func open() async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now)
    }

    /// A record as the Mac sends it: without notes and review.
    static func official(_ id: String, log: String, left: String = "[]", more: String = "") throws -> GameRecord {
        try GameRecord(Data("""
        {"v":1,"id":"\(id)","of":null,"kind":"devices","begun":"2027-01-05T19:42:10+02:00","start":null,\
        "white":{"device":"mac"},"black":{"device":"iphone"},"clock":null,"log":"\(log)","left":\(left),"now":null,\
        "aids":[],"played":[0,""],"del":{"on":false,"at":[0,""],"seen":null}\(more)}
        """.utf8))
    }

    @Test func savedReplacedAndListed() async throws {
        let database = try await open()
        try await database.saveLinked(Self.official("a", log: "e2e4 e7e5", left: "[null,null]"))
        #expect(try await database.game("a")?.log == "e2e4 e7e5")
        #expect(try await database.unfinished().map(\.id) == ["a"])
        // The iPhone's own move gives way to the Mac's end.
        try await database.saveLinked(Self.official("a", log: "e2e4 0-1:resignation", left: "[null,null]"))
        #expect(try await database.game("a")?.log == "e2e4 0-1:resignation")
        #expect(try await database.unfinished().isEmpty)
        #expect(try await database.linkedGames().map(\.id) == ["a"])
    }

    @Test func notesAndUnknownKeysStay() async throws {
        let database = try await open()
        try await database.saveLinked(Self.official("a", log: "e2e4", left: "[null]", more: #","notes":{"you":["w",[5,"x"]]},"later":7"#))
        try await database.saveLinked(Self.official("a", log: "e2e4 e7e5", left: "[null,null]"))
        let game = try #require(try await database.game("a"))
        #expect(game.you == .white && game.json["later"] == .int(7))
        #expect(game.played.device == database.deviceID)
    }

    @Test func theSameAgainWritesNothing() async throws {
        let database = try await open()
        let game = try Self.official("a", log: "e2e4", left: "[null]")
        try await database.saveLinked(game)
        let first = try #require(try await database.game("a"))
        clock.set(1_800_000_100)
        try await database.saveLinked(game)
        #expect(try await database.game("a") == first)
    }

    @Test func aGameWithoutAMoveAfterAllIsRemoved() async throws {
        let database = try await open()
        try await database.saveLinked(Self.official("a", log: "e2e4", left: "[null]"))
        try await database.removeLinked("a")
        #expect(try await database.game("a") == nil)
        #expect(try await database.unfinished().isEmpty)
        #expect(try await database.linkedGames().isEmpty)
    }

    @Test func otherGamesAreNotTheLinksToRemove() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("c"), log: "e2e4", left: [1], now: [1, 1])
        try await database.removeLinked("c")
        #expect(try await database.game("c") != nil)
        #expect(try await database.linkedGames().isEmpty)
    }
}

extension LinkStoreTests {
    @Test func theLinksMemoryStaysOnThisDevice() async throws {
        let database = try await open()
        #expect(try await database.linkMemory() == nil)
        try await database.keepLinkMemory(Data(#"{"latest":"a","left":[7],"withdrawn":[]}"#.utf8))
        let kept = try #require(try await database.linkMemory())
        #expect(try JSON(kept)["latest"]?.string == "a")
    }
}
