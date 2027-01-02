import Foundation
@testable import Storage
import Testing

/// Databases and synced records as released versions made them, with invented games only. Every later version
/// has to open them and merge with them.
@Suite struct ReleasedDataTests {
    static let versions = ["1.0.0", "1.0.2"]
    static let games = ["1111111111111111aaaaaaaaaaaaaaaa", "2222222222222222bbbbbbbbbbbbbbbb", "3333333333333333cccccccccccccccc",
                        "50d858e0985ecc7f60418aaf0cc5ab58", "a35f4a2dec133f58fa6d2e1932cc4c72"]

    static func file(_ version: String, _ name: String) throws -> URL {
        try #require(Bundle.module.url(forResource: "Fixtures/released-\(version)/\(name)", withExtension: nil))
    }

    static func records(_ version: String) throws -> [(name: String, body: Data)] {
        let all = try JSONSerialization.jsonObject(with: Data(contentsOf: file(version, "records.json")))
        return try #require(all as? [[String: String]]).map { ($0["name"]!, Data($0["body"]!.utf8)) }
    }

    /// A copy of that version's database, opened by this one.
    static func upgraded(_ version: String, in folder: Folder) async throws -> GameDatabase {
        try FileManager.default.createDirectory(at: folder.url, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: file(version, "games.sqlite"), to: folder.url.appending(path: "Games.sqlite"))
        return try await GameDatabase.open(in: folder.url, keptDeviceID: nil, hasKeychain: false)
    }

    @Test(arguments: versions) func itsDatabaseOpensWithEverythingInIt(version: String) async throws {
        let folder = Folder()
        let database = try await Self.upgraded(version, in: folder)
        for (name, body) in try Self.records(version) {
            #expect(try await database.read { try GameDatabase.body(name, $0) } == JSON(body), "\(name)")
        }
        for id in Self.games { #expect(try await database.libraryGame(id) != nil, "\(id)") }
        #expect(try await database.unfinished().map(\.id).contains("1111111111111111aaaaaaaaaaaaaaaa"))
        #expect(try await database.game("50d858e0985ecc7f60418aaf0cc5ab58")?.json["review"] != nil)
        #expect(try await database.linkedGames().map(\.id) == ["3333333333333333cccccccccccccccc"])
        #expect(try await database.setting("lesson-forks")?.int == (version == "1.0.2" ? 3 : nil))
        #expect(try await database.heldCounts() == HeldCounts())
    }

    @Test(arguments: versions) func itsRecordsArriveThroughICloud(version: String) async throws {
        let folder = Folder()
        let database = try await GameDatabase.open(in: folder.url, keptDeviceID: nil, hasKeychain: false)
        let sent = try Self.records(version).map { CloudRecordData(item: CloudItem(name: $0.name, body: $0.body), system: Data()) }
        _ = try await database.receive(sent)
        for (name, body) in try Self.records(version) where !name.hasPrefix("day-") {
            #expect(try await database.read { try GameDatabase.body(name, $0) } == JSON(body), "\(name)")
        }
        #expect(try await database.heldCounts() == HeldCounts())
    }

    /// A merge writes an empty table of notes into a game that had none. Nothing else changes, and no second
    /// version of a game appears.
    @Test(arguments: versions) func mergingWithItsOwnRecordsLosesAndDoublesNothing(version: String) async throws {
        let folder = Folder()
        let database = try await Self.upgraded(version, in: folder)
        let sent = try Self.records(version).map { CloudRecordData(item: CloudItem(name: $0.name, body: $0.body), system: Data()) }
        let changes = try await database.receive(sent)
        #expect(!changes.contains { if case .secondVersion = $0 { true } else { false } })
        for (name, body) in try Self.records(version) {
            var now = try #require(try await database.read { try GameDatabase.body(name, $0) })
            if now["notes"] == .object([:]), try JSON(body)["notes"] == nil, case .object(var object) = now {
                object["notes"] = nil
                now = .object(object)
            }
            #expect(try now == JSON(body), "\(name)")
        }
        #expect(try await database.unfinished().count == 1)
    }
}
