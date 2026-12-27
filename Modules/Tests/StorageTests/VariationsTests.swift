import ChessCore
import Foundation
@testable import Storage
import Testing

@Suite struct VariationsTests {
    static func moves(_ text: String) -> [Move] { text.split(separator: " ").map { Move(uci: String($0))! } }
    static let line = moves("e2e4 e7e5 f1c4 g8f6")
    /// Held by the suite: a `Folder` used only for its address is removed at once, and the database makes it again for good.
    let folder = Folder()

    /// A database with one game of four half-moves.
    func database(_ log: String = "e2e4 e7e5 f1c4 g8f6 1-0:resignation") async throws -> (GameDatabase, String) {
        let database = try await GameDatabase.open(in: folder.url, keptDeviceID: nil)
        let game = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: ComputerPlayer(setting: 1067, label: 1000))
        try await database.savePlay(of: game, log: log, left: [], now: nil)
        return (database, game.id)
    }

    static func tree(_ database: GameDatabase, _ id: String) async throws -> Variations { Variations(try #require(try await database.game(id))) }

    /// The values of the data reference, section 19.
    @Test func placesAreNamedAsDocumented() {
        #expect(Variations.place(after: []) == "0")
        #expect(Variations.place(after: Self.moves("e2e4 e7e5 d1h5 b8c6 f1c4")) == "916ad30524fb")
        #expect(Variations.place(after: Self.moves("e2e4 e7e5 d1h5 b8c6 f1c4 g7g6")) == "49396985ddc9")
        #expect(Variations.place(after: Self.moves("e2e4 e7e5 d1h5 b8c6 f1c4 g7g6 h5f3")) == "30c141d6ad5e")
    }

    @Test func aLineIsKeptBesideTheGame() async throws {
        let (database, id) = try await self.database()
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 b8c6"))
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 g8f6"))
        try await database.addVariation(id, Self.moves("e2e4 e7e5 b1c3"))
        let tree = try await Self.tree(database, id), branch = Array(Self.line.prefix(2))
        #expect(tree.moves(after: branch).map(\.uci) == ["g1f3", "b1c3"])
        #expect(tree.moves(after: Self.moves("e2e4 e7e5 g1f3")).map(\.uci) == ["b8c6", "g8f6"])
        // The game itself stays as it is.
        #expect(try await database.game(id)?.log == "e2e4 e7e5 f1c4 g8f6 1-0:resignation")
    }

    @Test func theGamesOwnMovesAreNoVariation() async throws {
        let (database, id) = try await self.database()
        try await database.addVariation(id, Self.line)
        let before = try await database.game(id)?.json["notes"]
        #expect(try await Self.tree(database, id).isEmpty)
        if case .object(let notes)? = before { #expect(notes.keys.allSatisfy { $0 == "you" }) }
    }

    /// Removing a line takes what follows it too, and adding it again brings only that move back.
    @Test func removing() async throws {
        let (database, id) = try await self.database()
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 b8c6 f1b5"))
        try await database.removeVariation(id, Self.moves("e2e4 e7e5 g1f3 b8c6"))
        #expect(try await Self.tree(database, id).moves(after: Self.moves("e2e4 e7e5 g1f3")).isEmpty)
        #expect(try await Self.tree(database, id).moves(after: Array(Self.line.prefix(2))).map(\.uci) == ["g1f3"])
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 b8c6"))
        #expect(try await Self.tree(database, id).moves(after: Self.moves("e2e4 e7e5 g1f3 b8c6")).isEmpty)
    }

    /// One device removes a line in which the other one was still working. It's shown again.
    @Test func aLivingMoveKeepsThoseBeforeIt() async throws {
        let cloud = PretendCloud(), a = try Device("aaaaaaaa", cloud), b = try Device("bbbbbbbb", cloud)
        try await a.play("x", "e2e4 e7e5 1-0:resignation")
        try await a.database.addVariation("x", Self.moves("e2e4 c7c5 g1f3"))
        try await a.sync(); try await b.sync()
        try await a.database.removeVariation("x", Self.moves("e2e4 c7c5"))
        try await b.database.addVariation("x", Self.moves("e2e4 c7c5 g1f3 d7d6"))
        for _ in 0..<3 { try await a.sync(); try await b.sync() }
        for device in [a, b] {
            let tree = try await Self.tree(device.database, "x")
            #expect(tree.moves(after: Self.moves("e2e4")).map(\.uci) == ["c7c5"])
            #expect(tree.moves(after: Self.moves("e2e4 c7c5 g1f3")).map(\.uci) == ["d7d6"])
        }
    }

    @Test func aFilesOwnVariationsAreThereAndCanBeRemoved() async throws {
        let database = try await GameDatabase.open(in: folder.url, keptDeviceID: nil)
        _ = try await database.importGames(Data("[White \"A\"]\n[Black \"B\"]\n[Result \"*\"]\n\n1. e4 e5 (1... c5 2. Nf3 (2. Nc3)) (1... e6) 2. Nf3 *\n".utf8))
        let id = try #require(try await database.library().first).id
        let first = Self.moves("e2e4"), sicilian = Self.moves("e2e4 c7c5")
        #expect(try await Self.tree(database, id).moves(after: first).map(\.uci) == ["c7c5", "e7e6"])
        #expect(try await Self.tree(database, id).moves(after: sicilian).map(\.uci) == ["g1f3", "b1c3"])
        try await database.addVariation(id, Self.moves("e2e4 c7c5 d2d4"))
        try await database.removeVariation(id, Self.moves("e2e4 e7e6"))
        #expect(try await Self.tree(database, id).moves(after: first).map(\.uci) == ["c7c5"])
        #expect(try await Self.tree(database, id).moves(after: sicilian).map(\.uci) == ["g1f3", "b1c3", "d2d4"])
        let written = String(decoding: try await database.exportPGN([id]).data, as: UTF8.self)
        #expect(written.contains("(1... c5 2. Nf3 (2. Nc3) (2. d4))") && !written.contains("e6"))
    }

    @Test func yourLinesAreInTheExport() async throws {
        let (database, id) = try await self.database()
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 b8c6"))
        try await database.addVariation(id, Self.moves("e2e4 e7e5 g1f3 g8f6"))
        let written = String(decoding: try await database.exportPGN([id]).data, as: UTF8.self)
        #expect(written.contains("(2. Nf3 Nc6 (2... Nf6))"))
    }

    @Test func nonsenseIsLeftAlone() async throws {
        let (database, id) = try await self.database()
        try await database.setNote(id, "l:ffffffffffff", .object(["m": .string("a1a1"), "from": .string("nowhere"), "n": .int(1)]))
        try await database.setNote(id, "l:eeeeeeeeeeee", .string("x"))
        #expect(try await Self.tree(database, id).isEmpty)
    }

    @Test func linesFromABoardBecomeNotes() throws {
        func moves(_ text: String) -> [Move] { text.split(separator: " ").compactMap { Move(uci: String($0)) } }
        let own = moves("e2e4 e7e5"), lines = [moves("e2e4 c7c5 g1f3"), moves("d2d4"), moves("e2e4 c7c5 b1c3")]
        let tree = Variations(lines: lines, beside: own, start: .start)
        #expect(tree.moves(after: moves("e2e4")) == moves("c7c5"))
        #expect(tree.moves(after: moves("e2e4 c7c5")) == moves("g1f3 b1c3"))
        #expect(tree.moves(after: []) == moves("d2d4"))
        let record = GameRecord.fromBoard(begun: .now, start: nil, moves: own, lines: lines)
        #expect(Variations(record) == Variations(try GameRecord(record.json)))
        for path in ["", "e2e4", "e2e4 c7c5"].map(moves) { #expect(Variations(record).moves(after: path) == tree.moves(after: path)) }
        #expect(GameRecord.fromBoard(begun: .now, start: nil, moves: own).json["notes"].map { "\($0)" } == GameRecord.fromBoard(begun: .now, start: nil, moves: own, lines: []).json["notes"].map { "\($0)" })
    }
}
