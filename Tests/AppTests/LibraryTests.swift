import ChessCore
import Foundation
import Storage
import Testing
@testable import MateoTest

/// Games and the analysis board without their screens.
@MainActor @Suite struct LibraryTests {
    let folder = URL.temporaryDirectory.appending(path: "LibraryTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    func database() async throws -> GameDatabase {
        try await GameDatabase.open(in: folder, keptDeviceID: nil, hasKeychain: false)
    }

    @Test func gamesAreGroupedByDayAndReadInPages() async throws {
        let database = try await database()
        _ = try await database.importGames(Data(TestHooks.samplePGN.utf8))
        try await database.setName("Me", on: [.chessCom], isYou: true)
        let model = GamesModel()
        await model.reload(database)
        #expect(model.loaded && model.all == 3 && model.found == 3 && model.deleted == 0)
        #expect(model.days.count == 3 && model.days.map(\.games.count) == [1, 1, 1])
        let games = model.days.flatMap(\.games)
        #expect(games.map(LibraryWording.headline) == ["Won in 4 moves", "Lost in 10 moves", "Draw in 5 moves"])
        #expect(LibraryWording.players(games[0]) == "Anna" && LibraryWording.players(games[2]) == "Cara – Dan")
        model.filter.words = "lost"
        await model.reload(database)
        #expect(model.found == 1 && model.all == 3 && model.isFiltered)
    }

    @Test func datesAreSaidAsFarAsTheyAreKnown() {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 12))!
        func day(_ begun: String?) -> String {
            LibraryWording.day(begun, today: today, calendar: calendar, locale: Locale(identifier: "en_US"))
        }
        #expect(day("2026-12-27T09:00:00+02:00") == "Today")
        #expect(day("2026-12-26") == "Yesterday")
        #expect(day("2026-12-21") == "December 21")
        #expect(day("2025-12-21") == "December 21, 2025")
        #expect(day("2026-11") == "November 2026")
        #expect(day("2026") == "2026")
        #expect(day(nil) == "No date")
    }

    @Test func theImportSaysWhatHappened() async throws {
        let database = try await database()
        let first = try await database.importGames(Data(TestHooks.samplePGN.utf8))
        #expect(LibraryWording.added(first) == "3 of 4 games added")
        #expect(LibraryWording.notes(first) == ["Game 4 has an illegal move at move 2."])
        let again = try await database.importGames(Data(TestHooks.samplePGN.utf8))
        #expect(LibraryWording.added(again) == "No games added")
        #expect(LibraryWording.notes(again).first == "3 were already in your games.")
        #expect(LibraryWording.added(try await database.importGames(Data("hello".utf8))) == "No games added")
        #expect(LibraryWording.added(try await database.importGames(Data())) == "No games in this file")
    }

    private func play(_ moves: String, on model: AnalysisModel) {
        for move in moves.split(separator: " ") { model.board.play(Move(uci: String(move))!) }
    }

    @Test func theAnalysisBoardKeepsEveryLine() throws {
        let model = AnalysisModel()
        play("e2e4 e7e5 g1f3", on: model)
        #expect(model.notation == ["e4", "e5", "Nf3"] && model.ply == 3 && !model.walk.isInBranch)
        model.look(at: 1)
        #expect(model.board.game.position == model.position && model.position.sideToMove == .black)
        play("c7c5 g1f3", on: model)
        #expect(model.notation == ["e4", "e5", "Nf3"], "the first line stays")
        #expect(model.walk.isInBranch && model.ply == 3 && model.count == 3)
        #expect(model.walk.rows(at: 1).map { $0.moves.map(\.uci) } == [["c7c5", "g1f3"]])
        // Back and forward stay in the line that was open.
        model.step(-1)
        #expect(model.path.map(\.uci) == ["e2e4", "c7c5"] && model.count == 3)
        // A move another line has already only goes there.
        model.look(at: 1)
        play("e7e5", on: model)
        #expect(!model.walk.isInBranch && model.ply == 2 && model.count == 3)
        // At its end the first line grows.
        model.look(at: 3)
        play("b8c6", on: model)
        #expect(model.moves.count == 4 && !model.walk.isInBranch)
    }

    @Test func whatFollowsOnTheAnalysisBoardCanGo() throws {
        let model = AnalysisModel()
        play("e2e4 e7e5 g1f3 b8c6", on: model)
        model.look(at: 2)
        play("b1c3 g8f6", on: model)
        model.look(at: 0)
        play("d2d4", on: model)
        // In a line of its own, only that line gets shorter.
        model.walk.go(along: ["e2e4", "e7e5", "b1c3"].map { Move(uci: $0)! })
        #expect(model.canRemoveWhatFollows)
        model.removeWhatFollows()
        #expect(model.walk.rows(at: 2).map { $0.moves.map(\.uci) } == [["b1c3"]] && model.moves.count == 4)
        // In the first line, the lines that leave it later go with it.
        model.walk.go(to: 1)
        model.removeWhatFollows()
        #expect(model.moves.map(\.uci) == ["e2e4"] && model.lines.map { $0.map(\.uci) } == [["d2d4"]])
        #expect(!model.canRemoveWhatFollows && model.board.game.position == model.position)
        // A line can go from its first move on.
        model.walk.remove([Move(uci: "d2d4")!])
        #expect(model.lines.isEmpty && model.walk.variations.isEmpty)
    }

    @Test func theLinesOfTheAnalysisBoardAreAddedToGames() async throws {
        let database = try await database()
        let model = AnalysisModel()
        play("e2e4 e7e5", on: model)
        model.look(at: 1)
        play("c7c5 g1f3", on: model)
        let record = model.record(white: "", black: "", result: nil)
        try await database.add(record)
        let saved = try #require(try await database.game(record.id))
        #expect(Variations(saved).moves(after: [Move(uci: "e2e4")!]).map(\.uci) == ["c7c5"])
        #expect(Variations(saved).moves(after: ["e2e4", "c7c5"].map { Move(uci: $0)! }).map(\.uci) == ["g1f3"])
        #expect(GameReplay(saved)?.moves.map(\.uci) == ["e2e4", "e7e5"])
    }

    @Test func aDrawByRuleDoesNotStopTheAnalysisBoard() throws {
        let model = AnalysisModel()
        let knights = ["g1f3", "g8f6", "f3g1", "f6g8"]
        for move in knights + knights + ["e2e4"] { model.board.play(Move(uci: move)!) }
        #expect(model.count == 9)
    }

    @Test func theBoardYouLeftOpenComesBack() async throws {
        let database = try await database()
        let model = AnalysisModel()
        model.load(try Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"))
        model.board.play(Move(uci: "e2e4")!)
        await model.keep(database)
        let other = AnalysisModel()
        await other.restore(database)
        #expect(other.start == model.start && other.moves == model.moves && other.ply == 1)
        model.board.play(Move(uci: "e8e7")!)
        model.look(at: 1)
        model.board.play(Move(uci: "e8d7")!)
        await model.keep(database)
        let third = AnalysisModel()
        await third.restore(database)
        #expect(third.lines == model.lines && third.path == model.path && third.walk.isInBranch)
        // The version before kept only one line and how far you were in it.
        try await database.setLocal("analysis", .object(["start": .string(Position.start.fen), "moves": .string("e2e4 e7e5"), "ply": .int(1)]))
        await third.restore(database)
        #expect(third.moves.count == 2 && third.ply == 1 && third.lines.isEmpty)
    }

    @Test func settingUpAPosition() throws {
        var setup = Setup(.start)
        #expect(setup.fen == "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
        setup.chosen = nil
        setup.press(Square("h1")!)
        #expect(setup.fen == "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBN1 w Qkq - 0 1")
        setup.clear()
        guard case .failure(let problem) = setup.position else { Issue.record("an empty board is no position"); return }
        #expect(problem.text == "Each side needs exactly one king.")
        setup.chosen = Piece(side: .white, kind: .king)
        setup.press(Square("e1")!)
        setup.chosen = Piece(side: .black, kind: .king)
        setup.press(Square("e8")!)
        guard case .success(let position) = setup.position else { Issue.record("two kings are a position"); return }
        #expect(position.fen == "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
    }
}
