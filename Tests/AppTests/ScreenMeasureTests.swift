import BoardUI
import ChessCore
import Foundation
import GameSession
import Storage
import SwiftUI
import Testing
@testable import MateoTest

private let isWanted = ProcessInfo.processInfo.environment["MATEO_MEASURE_SCREENS"] != nil

/// The limits of the lists, puzzles, progress, import, export, and of leaving the app and coming back (performance strategy).
/// Run by hand on a quiet device with a release build, like `ReviewEngineTests`, with TEST_RUNNER_MATEO_MEASURE_SCREENS=1.
/// It uses folders of its own. Each line that starts with `M|` is a figure to keep.
@MainActor @Suite(.serialized, .enabled(if: isWanted)) struct ScreenMeasureTests {
    private let clock = ContinuousClock()

    /// Several times each. The slowest has to meet the limit.
    private func measure(_ name: String, times: Int, target: Double, limit: Double, _ work: () async throws -> Void) async throws {
        var all: [Double] = []
        for _ in 0..<times { all.append(Double(try await clock.measure { try await work() } / .microseconds(1)) / 1000) }
        all.sort()
        print("M|\(name), ms, middle and slowest of \(times)|\(String(format: "%.1f %.1f", all[times / 2], all[times - 1]))|\(Int(target)) \(Int(limit))")
        #expect(all[times - 1] <= limit, "\(name)")
    }

    private func open(_ opponent: @escaping (GameRecord, EngineLoaders) -> any Opponent = { _, _ in ScriptedOpponent("e7e5") }) async throws -> (AppModel, URL) {
        let folder = URL.temporaryDirectory.appending(path: "ScreenMeasure-\(UUID().uuidString)", directoryHint: .isDirectory)
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: opponent)
        await app.open()
        return (app, folder)
    }

    /// So many different games: the 120 real ones again and again, on other days.
    private static func file(_ count: Int) throws -> Data {
        let games = try ReviewEngineTests.games(120)
        // Each game's moves are worked out once.
        let moves = games.map { game in
            var text = "", position = Position.start
            for move in game {
                if position.sideToMove == .white { text += "\(position.fullmoveNumber). " }
                text += position.san(for: move) + " "
                position = position.applying(move)
            }
            return text
        }
        var text = ""
        for index in 0..<count {
            let day = Date(timeIntervalSince1970: 1_500_000_000 + Double(index) * 86_400).formatted(.iso8601.year().month().day().dateSeparator(.omitted))
            text += "[Event \"Game \(index)\"]\n[Date \"\(day.prefix(4)).\(day.dropFirst(4).prefix(2)).\(day.dropFirst(6))\"]\n[White \"Anna\"]\n[Black \"Ben\"]\n[Result \"1-0\"]\n\n"
            text += moves[index % moves.count] + "1-0\n\n"
        }
        return Data(text.utf8)
    }

    @Test func importExportAndStepping() async throws {
        let (app, folder) = try await open(), database = try #require(app.database), file = try Self.file(1000)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await measure("import 1,000 games", times: 1, target: 2000, limit: 5000) {
            let added = try await database.importGames(file).added
            #expect(added == 1000)
        }
        try await measure("export 1,000 games", times: 3, target: 2000, limit: 5000) { _ = try await database.exportPGN() }

        let line = try #require(try await database.library().first), record = try #require(try await database.game(line.id))
        let model = try #require(SavedGameModel(record: record, line: line))
        model.look(at: 0)
        let show = Shown(SavedGameScreen(app: app, model: model, close: {}, analyse: { _, _ in }, changed: {}))
        try await Task.sleep(for: .seconds(2))
        try await measure("stepping to the next move, with its drawing", times: 30, target: 50, limit: 100) { model.step(1); await show.draw() }
        show.close()
    }

    /// The list with as many games as one file may hold.
    @Test func twentyThousandGames() async throws {
        let (app, folder) = try await open(), database = try #require(app.database), file = try Self.file(20_000)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await measure("import 20,000 games", times: 1, target: 40_000, limit: 100_000) {
            let added = try await database.importGames(file).added
            #expect(added == 20_000)
        }
        // The first time the openings are named beside the list.
        let first = Shown(GamesScreen(app: app))
        try await Task.sleep(for: .seconds(20))
        first.close()

        try await measure("Games opens with 20,000 games, with its drawing", times: 10, target: 50, limit: 100) {
            let model = GamesModel(), show = Shown(GamesScreen(app: app, model: model))
            while !model.loaded { try await Task.sleep(for: .milliseconds(1)) }
            await show.draw()
            #expect(model.all == 20_000 && model.found == 20_000)
            show.close()
        }
        let model = GamesModel(), show = Shown(GamesScreen(app: app, model: model))
        while !model.loaded { try await Task.sleep(for: .milliseconds(1)) }
        let words = ["Anna", "Ben 2030", "Game", "Sicilian", "Ann Be"]
        var turn = 0
        try await measure("search in 20,000 games, with its drawing", times: 10, target: 50, limit: 100) {
            model.filter = LibraryFilter(words: words[turn % words.count])
            turn += 1
            await model.reload(database)
            await show.draw()
        }
        show.close()
    }

    @Test func puzzlesAndProgress() async throws {
        let (app, folder) = try await open(), database = try #require(app.database)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try #require(Bundle.main.url(forResource: "Collection", withExtension: "sqlite"))
        let collection = try PuzzleCollection(contentsOf: file), ids = try collection.puzzles(rated: 900...1300)
        try #require(ids.count > 3000)
        // Ten puzzles a day for ten months.
        var store = DatabasePractice(database: database)
        try await store.chooseStart(1000)
        for index in 0..<3000 {
            let puzzle = try #require(try collection.puzzle(ids[index * (ids.count / 3000)]))
            store.now = { Date.now.addingTimeInterval(Double(index / 10 - 300) * 86_400 + Double(index % 10) * 60) }
            let card = PuzzleCard(id: puzzle.id, fen: "", line: "", opponentMovesFirst: true, rating: puzzle.rating, deviation: puzzle.deviation, kind: .session)
            try await store.add(AttemptNote(card: card, solved: index % 9 < 5, wrong: nil, milliseconds: 20_000))
        }
        try await measure("next ten puzzles after 3,000", times: 10, target: 100, limit: 200) {
            let puzzles = PuzzlesModel(collection: collection, store: DatabasePractice(database: database))
            await puzzles.refresh()
            #expect(puzzles.overview?.next.count == 10)
        }
        let patterns = try PuzzlePatterns(contentsOf: file)
        try await measure("progress after 3,000 puzzles", times: 10, target: 100, limit: 300) {
            let progress = ProgressModel(database: database, patterns: patterns)
            await progress.refresh()
            #expect(progress.shown?.figures.puzzleRating != nil)
        }
    }

    /// Leaving saves the game and gives back the engines. Coming back loads them again.
    @Test func leavingAndComingBack() async throws {
        let (app, folder) = try await open({ $1.opponent(for: $0) })
        defer { try? FileManager.default.removeItem(at: folder) }
        let engines = app.engines
        // The first time after installing, Maia-3 is made ready for the device. That has a limit of its own.
        print("M|Maia-3 the first time in this copy|\(try await clock.measure { _ = try await engines.maia.maia() })|3 5 s")
        try await measure("both engines ready again", times: 5, target: 500, limit: 1000) {
            await app.rest()
            let start = clock.now
            async let maia = engines.maia.maia()
            async let stockfish = engines.stockfish.stockfish()
            _ = try await (maia, stockfish)
            print("M|of which loading|\(clock.now - start)")
        }
        app.choice.side = .white
        app.startGame()
        for word in ["e2e4", "d2d4", "g1f3"] {
            for _ in 0..<500 where app.game?.isYourTurn != true { try await Task.sleep(for: .milliseconds(20)) }
            guard let game = app.game, let move = Move(uci: word), game.board.game.position.legalMoves().contains(move) else { break }
            game.board.play(move)
        }
        #expect(app.game?.moves.isEmpty == false)
        try await measure("the game is saved on leaving", times: 5, target: 100, limit: 100) {
            await app.disappeared()
            app.appeared()
        }
        await app.rest()
    }
}

/// A screen in a window, drawn when asked.
@MainActor private struct Shown {
    /// SwiftUI takes in the change once the main thread is free again.
    private func settled() async { await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } } }

    #if os(iOS)
    private let window: UIWindow
    init(_ view: some View) {
        window = UIWindow(windowScene: UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!)
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
    }
    func draw() async { await settled(); window.layoutIfNeeded(); CATransaction.flush() }
    func close() { window.isHidden = true }
    #else
    private let window: NSWindow
    init(_ view: some View) {
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1000, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        window.orderFront(nil)
    }
    func draw() async { await settled(); window.contentView?.layoutSubtreeIfNeeded(); window.displayIfNeeded(); CATransaction.flush() }
    func close() { window.close() }
    #endif
}
