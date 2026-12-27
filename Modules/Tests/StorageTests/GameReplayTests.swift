import ChessCore
import Foundation
@testable import Storage
import Synchronization
import Testing

/// Showing saved games, also the ones a `GameState` can't restore, and writing them out again.
@Suite struct GameReplayTests {
    let folder = Folder(), clock = FakeClock()

    func open() async throws -> GameDatabase {
        try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now)
    }

    func imported(_ text: String) async throws -> (GameDatabase, GameRecord) {
        let database = try await open()
        _ = try await database.importGames(Data(text.utf8))
        let id = try await database.library()[0].id
        return (database, try #require(try await database.game(id)))
    }

    @Test func aGameThatGoesOnAfterADrawByRuleIsShownWhole() async throws {
        // The position after the knights come home the second time is a draw here, but the file plays on.
        let shuffle = "1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 5. e4 e5 6. d4 exd4 7. Qxd4"
        let (_, record) = try await imported(pgn(moves: shuffle, result: "1-0", more: "[TimeControl \"1/86400\"]"))
        let replay = try #require(GameReplay(record))
        #expect(replay.moves.count == 13 && replay.positions.count == 14 && !replay.isCut)
        #expect(replay.outcome?.result == .white)
        #expect(replay.notation.suffix(3) == ["d4", "exd4", "Qxd4"])
        #expect(replay.captured(by: .black, at: 13) == [.pawn])
        #expect(replay.captured(by: .white, at: 13) == [.pawn])
        #expect(replay.captured(by: .white, at: 11).isEmpty)
        for ply in 0...13 {
            let game = replay.game(at: ply)
            #expect(game.position.fen.split(separator: " ")[0] == replay.positions[ply].fen.split(separator: " ")[0])
            #expect(game.moves.last == (ply == 0 ? nil : replay.moves[ply - 1]))
        }
    }

    @Test func aGameFromAPositionAndWithHalfItsClocksIsShown() async throws {
        let (_, record) = try await imported(pgn(
            moves: "1... Kd7 {[%clk 0:00:05]} 2. e4", result: "*",
            more: "[SetUp \"1\"]\n[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 99 1\"]\n[TimeControl \"300+0\"]"))
        let replay = try #require(GameReplay(record))
        #expect(replay.start.fen == "4k3/8/8/8/8/8/4P3/4K3 b - - 99 1")
        #expect(replay.clocks == [5000, nil])
        #expect(replay.game(at: 2).position.piece(on: Square("e4")!)?.kind == .pawn)
    }

    @Test func takebacksAreAppliedAndABrokenLogIsCut() async throws {
        let database = try await open()
        try await database.savePlay(of: newGame("a"), log: "e2e4 e7e5 <2 d2d4 d7d5", left: [1, 2, nil, 3, 4], now: [1, 1])
        let saved = try #require(try await database.game("a"))
        let replay = try #require(GameReplay(saved))
        #expect(replay.moves.map(\.uci) == ["d2d4", "d7d5"] && replay.clocks == [3, 4] && !replay.isCut)
        var broken = try #require(try await database.game("a"))
        broken.set("log", .string("e2e4 e7e4 d2d4"))
        let cut = try #require(GameReplay(broken))
        #expect(cut.moves.map(\.uci) == ["e2e4"] && cut.isCut)
    }

    @Test func checkmateTipsTheKingOnTheLastPosition() async throws {
        let (_, record) = try await imported(pgn(moves: foolsMate, result: "0-1"))
        let replay = try #require(GameReplay(record))
        #expect(replay.game(at: 4).outcome == Outcome(.black, .checkmate))
        #expect(replay.game(at: 3).outcome == nil)
    }

    @Test func everythingIsWrittenAndReadBackAsTheSameRecords() async throws {
        let database = try await open()
        let file = pgn(moves: "1. e4 {[%clk 0:09:59.9] a comment} (1. d4 d5 $1) e5 {[%clk 0:09:58]}", result: "1-0",
                       more: "[TimeControl \"600\"]\n[Termination \"Anna won on time\"]")
            + pgn(white: "Cara", black: "Dan", moves: "2... Kd7 3. e4", day: 2,
                  more: "[SetUp \"1\"]\n[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 0 2\"]")
        _ = try await database.importGames(Data(file.utf8))
        let id = GameRecord.newID()
        try await database.savePlay(of: newGame(id), log: "e2e4 e7e5 <2 d2d4 d7d5", left: [600_000, 599_000, nil, 590_000, 580_000], now: [1, 1])

        let progress = Mutex(0.0)
        let export = try await database.exportPGN { done in progress.withLock { $0 = max($0, done) } }
        let text = String(decoding: export.data, as: UTF8.self)
        #expect(progress.withLock { $0 } == 1 && export.games == 3)
        #expect(text.contains("[White \"You\"]") && text.contains("[Black \"Computer (about 1000)\"]"))
        #expect(text.contains("a comment") && text.contains("(1. d4 d5"))

        let other = try await GameDatabase.open(in: folder.url.appending(path: "other"), keptDeviceID: nil, clock: clock.now)
        let summary = try await other.importGames(Data(text.utf8))
        #expect(summary.added == 3 && summary.problems.isEmpty)
        let mine = try await database.library().map(\.id) + [id]
        #expect(Set(try await other.library().map(\.id)) == Set(mine))
        for one in mine {
            let old = try #require(try await database.game(one)), new = try #require(try await other.game(one))
            let a = try #require(GameReplay(old)), b = try #require(GameReplay(new))
            #expect(a.moves == b.moves && a.start == b.start && a.clocks == b.clocks && a.outcome == b.outcome)
            #expect(old.clock == new.clock)
        }
    }

    @Test func exportLeavesOutDeletedGamesAndCanTakeOneGame() async throws {
        let database = try await open()
        _ = try await database.importGames(Data((pgn(moves: "1. e4") + pgn(white: "Cara", moves: "1. d4", day: 2)).utf8))
        let games = try await database.library()
        let one = try await database.exportPGN([games[1].id])
        #expect(one.games == 1 && !String(decoding: one.data, as: UTF8.self).contains("Cara"))
        try await database.setDeleted(games[1].id, true)
        #expect(try await database.exportPGN().games == 1)
    }

    @Test func aPositionFromTheAnalysisBoardIsAdded() async throws {
        let database = try await open()
        let start = try Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
        let record = GameRecord.fromBoard(begun: Date(timeIntervalSince1970: 1_800_000_000), start: start,
                                          moves: [Move(uci: "e2e4")!, Move(uci: "e8d7")!], white: "Anna", black: nil, result: .draw)
        try await database.add(record)
        let games = try await database.library()
        #expect(games[0].kind == .board && games[0].white == "Anna" && games[0].black == "?")
        #expect(games[0].result == .draw && games[0].reason == .agreement && games[0].halfMoves == 2)
        let saved = try #require(try await database.game(record.id))
        let replay = try #require(GameReplay(saved))
        #expect(replay.start == start && replay.moves.count == 2)

        let mate = GameRecord.fromBoard(begun: .now, start: nil, moves: ["f2f3", "e7e5", "g2g4", "d8h4"].map { Move(uci: $0)! })
        #expect(mate.log == "f2f3 e7e5 g2g4 d8h4 0-1:checkmate")
        let open = GameRecord.fromBoard(begun: .now, start: nil, moves: [Move(uci: "e2e4")!])
        #expect(open.log == "e2e4" && open.start == nil)
    }

    @Test func aPositionWithoutAMoveIsNotKept() async throws {
        let database = try await open()
        try await database.add(.fromBoard(begun: .now, start: try Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"), moves: []))
        #expect(try await database.libraryCount() == 0)
    }
}
