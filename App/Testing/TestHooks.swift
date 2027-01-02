import ChessCore
import Foundation
import GameSession
import Scanning
import Storage
import SwiftUI
import Training
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Where the app keeps its data and who answers your moves. The test version can be started differently.
enum TestHooks {
    /// The app's own folder, in Application Support.
    static let folder: URL = {
        #if MATEO_TEST
        // -fresh starts without games, in a folder of its own. So does the app that carries the unit tests.
        if isFresh { return URL.temporaryDirectory.appending(path: "Mateo-\(UUID().uuidString)", directoryHint: .isDirectory) }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Mateo", directoryHint: .isDirectory)
    }()

    static var keeper: DeviceIDKeeper {
        #if MATEO_TEST
        if isFresh { return DeviceIDKeeper(service: "app.mateo.device.fresh") }
        #endif
        return DeviceIDKeeper()
    }

    @Sendable static func opponent(_ record: GameRecord, _ engines: EngineLoaders) -> any Opponent {
        #if MATEO_TEST
        // -replies "e7e5 b8c6" plays these moves in turn, and then fails.
        // -draws YES makes it take every draw, and -gives YES give up at once if it may.
        if let replies = UserDefaults.standard.string(forKey: "replies") {
            return ScriptedOpponent(replies, draws: UserDefaults.standard.bool(forKey: "draws"), gives: UserDefaults.standard.bool(forKey: "gives"))
        }
        #endif
        return engines.opponent(for: record)
    }

    /// iCloud, where this build has it.
    /// -cloud on, signedOut or unavailable is a pretend one in that state.
    @MainActor static func cloud() -> (any CloudService)? {
        #if MATEO_TEST
        switch UserDefaults.standard.string(forKey: "cloud") {
        case "on": return StillCloud(signedIn: .signedIn("test"))
        case "signedOut": return StillCloud(signedIn: .signedOut)
        case "unavailable": return StillCloud(signedIn: .unavailable)
        default: return isFresh ? nil : DeviceFeatures.container.map { AppleCloud(container: $0) }
        }
        #else
        return DeviceFeatures.container.map { AppleCloud(container: $0) }
        #endif
    }

    /// -call "accept e7e5" is a pretend friend in a pretend call: see PretendCall.
    static var callScript: String? {
        #if MATEO_TEST
        UserDefaults.standard.string(forKey: "call")
        #else
        nil
        #endif
    }

    @MainActor static func carrier(for session: LinkedSession) -> any LinkCarrying {
        #if MATEO_TEST
        // -table "accept e7e5" is a pretend other device: see PretendCarrier.
        if let script = UserDefaults.standard.string(forKey: "table") { return PretendCarrier(session: session, script: script) }
        #endif
        return LinkCarrier(session: session)
    }

    /// nil is the app's own.
    static var hint: GameModel.HintSource? {
        #if MATEO_TEST
        // -hint g1f3 always gives this one, and -hint none always fails.
        if let hint = UserDefaults.standard.string(forKey: "hint") { return { _ in [Move(uci: hint)].compactMap { $0 } } }
        #endif
        return nil
    }

    #if os(iOS)
    /// -scan offer, stopped, refused, empty or board is a pretend camera: see PretendCamera.
    @MainActor static func scan(_ store: ScanModelStore) -> ScanModel {
        #if MATEO_TEST
        if let script = UserDefaults.standard.string(forKey: "scan") {
            let camera = PretendCamera(script: script)
            return ScanModel(tools: camera.tools, camera: camera)
        }
        #endif
        return ScanModel(tools: .live(store), camera: LiveCamera())
    }
    #endif

    /// The app's own file. -puzzles test takes the small one made for the tests, and none takes none.
    static var collection: URL? {
        #if MATEO_TEST
        let choice = UserDefaults.standard.string(forKey: "puzzles")
        if choice == "none" { return nil }
        let name = choice == "test" ? "TestCollection" : "Collection"
        #else
        let name = "Collection"
        #endif
        return Bundle.main.url(forResource: name, withExtension: "sqlite")
    }

    static var puzzles: PuzzleCollection? { collection.flatMap { try? PuzzleCollection(contentsOf: $0) } }

    /// -today 2027-01-03 makes it that day for the puzzles.
    static var today: LocalDay {
        #if MATEO_TEST
        if let day = UserDefaults.standard.string(forKey: "today").flatMap({ LocalDay($0) }) { return day }
        #endif
        return LocalDay(Date(), in: .current)
    }

    @Sendable static func now() -> Date {
        #if MATEO_TEST
        if UserDefaults.standard.string(forKey: "today") != nil { return today.date }
        #endif
        return Date()
    }

    /// Puts games into a fresh database, for pictures and tests.
    /// Before the first opening in a fresh copy, -trouble damaged, copy, newer or full makes a file that can't be used,
    /// and says what to throw where no file could. copy leaves a good one of an earlier version beside the damaged one.
    @MainActor static func trouble(in folder: URL) async throws {
        #if MATEO_TEST
        guard isFresh, !hadTrouble, let trouble = UserDefaults.standard.string(forKey: "trouble") else { return }
        hadTrouble = true
        switch trouble {
        case "newer": throw DatabaseProblem.newer
        case "full": throw DatabaseProblem.full
        default: break
        }
        let files = FileManager.default, file = folder.appending(path: "Games.sqlite")
        if trouble == "copy" {
            // Closed again at the end of this scope, so everything is in the one file.
            do { await fill(try await GameDatabase.open(in: folder, keptDeviceID: nil)) }
            try files.moveItem(at: file, to: folder.appending(path: "Games version 1.sqlite"))
            for ending in ["-wal", "-shm"] { try? files.removeItem(at: folder.appending(path: "Games.sqlite" + ending)) }
        }
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(repeating: 7, count: 20_000).write(to: file)
        #endif
    }
    #if MATEO_TEST
    @MainActor private static var hadTrouble = false
    #endif

    /// -nospace YES: no move can be saved, as on a full device.
    static func checkSpace() throws {
        #if MATEO_TEST
        if isFresh, UserDefaults.standard.bool(forKey: "nospace") { throw DatabaseProblem.full }
        #endif
    }

    static func fill(_ database: GameDatabase) async {
        #if MATEO_TEST
        // -games "w 600+0 e2e4 e7e5;b - d2d4": your side, the clock, and the moves. The last one is the latest.
        for text in UserDefaults.standard.string(forKey: "games")?.split(separator: ";") ?? [] {
            let parts = text.split(separator: " ").map(String.init)
            guard isFresh, parts.count > 2 else { continue }
            let control = TimeControl(parts[1]), record = GameRecord.againstComputer(
                begun: .now, clock: control?.notation, human: parts[0] == "w" ? .white : .black, computer: ComputerPlayer(setting: 1067, label: 1000, pace: "natural"))
            let left = parts.indices.dropFirst(2).map { index in control.map { max($0.base * 1000 - 4_400 * (index / 2), 1000) } }
            let now = control.map { [$0.base * 1000 - 4_400 * (parts.count / 2), $0.base * 1000 - 3_900 * (parts.count / 2)] }
            try? await database.savePlay(of: record, log: parts.dropFirst(2).joined(separator: " "), left: left, now: now)
        }
        // -counted 12 puts in that many finished games against the computer, half of them won.
        let counted = UserDefaults.standard.integer(forKey: "counted")
        for index in 0..<(isFresh ? counted : 0) {
            let record = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: ComputerPlayer(setting: 1400, label: 1250, pace: "natural"))
            try? await database.savePlay(of: record, log: "e2e4 e7e5 \(index % 2 == 0 ? "1-0" : "0-1"):resignation", left: [nil, nil], now: nil)
        }
        // -practice sample puts in twelve weeks of puzzles from the test collection.
        if isFresh, UserDefaults.standard.string(forKey: "practice") == "sample", let puzzles {
            var store = DatabasePractice(database: database), left = (try? puzzles.puzzles(rated: 600...1900)) ?? [], seed = 7
            let start = today.date
            store.now = { start.addingTimeInterval(-84 * 86_400) }
            try? await store.chooseStart(950)
            for day in 0..<84 where day % 7 != 2 && day % 5 != 1 {
                store.now = { start.addingTimeInterval(Double(day - 83) * 86_400) }
                for _ in 0..<2 where !left.isEmpty {
                    seed = (seed * 1103 + 12_345) % 65_536
                    guard let puzzle = try? puzzles.puzzle(left.remove(at: seed % left.count)) else { continue }
                    let card = PuzzleCard(id: puzzle.id, fen: "", line: "", opponentMovesFirst: true, rating: puzzle.rating, deviation: puzzle.deviation, kind: .session)
                    try? await store.add(AttemptNote(card: card, solved: seed % 100 < 45 + day / 3, wrong: nil, milliseconds: 20_000))
                }
            }
        }
        // -import sample puts in some imported games, of which "Me" is you. -trash YES deletes the latest.
        if isFresh, UserDefaults.standard.string(forKey: "import") == "sample" {
            _ = try? await database.importGames(Data(samplePGN.utf8))
            try? await database.setName("Me", on: [.chessCom], isYou: true)
        }
        if isFresh, UserDefaults.standard.bool(forKey: "trash"), let latest = try? await database.library(limit: 1).first {
            try? await database.setDeleted(latest.id, true)
        }
        #endif
    }

    #if MATEO_TEST
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    private static var isFresh: Bool {
        arguments.contains("-fresh") || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// The checks and the measurements use the board for two.
    static var startsOnBoard: Bool { ["-board", "-measure", "-devices", "-position"].contains { arguments.contains($0) } }

    /// -screen puzzles, games or progress starts in that section, and analysis shows that board alone.
    static var screen: String? { UserDefaults.standard.string(forKey: "screen") }
    /// -on game, deleted, import or setup goes on from there.
    static var gamesPlace: String? { UserDefaults.standard.string(forKey: "on") }

    /// Games as two websites write them, one of them broken.
    static let samplePGN = """
        [Event "Live Chess"]
        [Site "Chess.com"]
        [Date "2026.12.26"]
        [White "Me"]
        [Black "Anna"]
        [Result "1-0"]
        [TimeControl "600"]
        [Termination "Me won by checkmate"]

        1. e4 {[%clk 0:09:58]} e5 {[%clk 0:09:56]} 2. Bc4 {[%clk 0:09:50]} Nc6 {[%clk 0:09:41]} 3. Qh5 {[%clk 0:09:45]} Nf6 {[%clk 0:09:30]} 4. Qxf7# 1-0

        [Event "Live Chess"]
        [Site "Chess.com"]
        [Date "2026.12.21"]
        [White "Ben"]
        [Black "Me"]
        [Result "1-0"]
        [TimeControl "900+10"]
        [Termination "Ben won by resignation"]

        1. d4 d5 2. c4 e6 3. Nc3 Nf6 4. Bg5 Be7 5. e3 O-O 6. Nf3 h6 7. Bh4 b6 8. cxd5 Nxd5 9. Bxe7 Qxe7 10. Nxd5 exd5 1-0

        [Event "Rated Rapid game"]
        [Site "Chess.com"]
        [Date "2026.11.03"]
        [White "Cara"]
        [Black "Dan"]
        [Result "1/2-1/2"]

        1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 5. e4 e5 1/2-1/2

        [Event "Broken"]
        [Site "Chess.com"]
        [White "Me"]
        [Black "Eve"]
        [Result "*"]

        1. e4 e5 2. Ke3 *

        """

    /// The state asked for with -show is on the screen. Scripts/capture.sh waits for this line.
    @MainActor static var isReady = false
    @MainActor static func markReady() {
        isReady = true
        print("K|ready")
        fflush(stdout)
    }

    /// -sheet settings, about, opening, fen, add, deleted, times or export opens that sheet, for a picture.
    static func wants(sheet: String) -> Bool { UserDefaults.standard.string(forKey: "sheet") == sheet }

    /// -tap "b7 a8" presses these squares of the game's board once it's open, for a picture.
    @MainActor private static func press(_ app: AppModel) {
        for name in (UserDefaults.standard.string(forKey: "tap") ?? "").split(separator: " ") {
            guard let square = Square.all.first(where: { $0.name == name }) else { continue }
            app.board.touchBegan(on: square, at: .zero)
            app.board.touchEnded(on: square)
        }
    }

    /// -show puzzles, start, puzzle, solved, missed, clock, new, stockfish, game, back, hint or over goes there first, for a picture. It takes the latest game.
    @MainActor static func show(_ app: AppModel) async {
        // A review says so itself, once it's finished.
        defer { if UserDefaults.standard.string(forKey: "show") != nil, reviewMoves == nil { markReady() } }
        guard let place = UserDefaults.standard.string(forKey: "show") else { return }
        while app.database == nil { try? await Task.sleep(for: .milliseconds(50)) }
        if ["puzzles", "start", "puzzle", "missed", "solved"].contains(place), let puzzles = app.puzzles {
            app.section = .puzzles
            while puzzles.overview == nil { try? await Task.sleep(for: .milliseconds(20)) }
            if place == "puzzles" { try? await Task.sleep(for: .seconds(1)); return }
            puzzles.start(.ten)
            if place == "start" { try? await Task.sleep(for: .seconds(1)); return }
            await puzzles.chooseStart(1000)
            guard let session = puzzles.session else { return }
            func solve() async {
                let mine = session.card?.line.split(separator: " ").dropFirst().enumerated().filter { $0.offset.isMultiple(of: 2) }.compactMap { Move(uci: $0.element) } ?? []
                for move in mine {
                    while session.stage != .yourMove { try? await Task.sleep(for: .milliseconds(50)) }
                    puzzles.board.play(move)
                }
                while session.change == nil { try? await Task.sleep(for: .milliseconds(20)) }
            }
            if place == "solved" || place == "missed" {
                await solve()
                session.next()
                while session.stage != .yourMove { try? await Task.sleep(for: .milliseconds(50)) }
                session.showSolution()
                session.next()
                await solve()
                if place == "missed" {
                    session.next()
                    while session.stage != .yourMove { try? await Task.sleep(for: .milliseconds(50)) }
                    if let wrong = puzzles.board.game.position.legalMoves().first(where: { $0.uci != session.card?.line.split(separator: " ")[1].description }) { puzzles.board.play(wrong) }
                }
            }
            try? await Task.sleep(for: .seconds(1)); return
        }
        if place == "stockfish" { app.choice.strength = .stockfish }
        if place == "link" { return }
        if place == "clock" {
            app.openClock()
            while app.chessClock == nil { try? await Task.sleep(for: .milliseconds(20)) }
            app.chessClock?.press(.far)
            return
        }
        if place == "new" || place == "stockfish" { app.chooseNewGame() } else if let latest = app.unfinished.first { app.resume(latest) }
        try? await Task.sleep(for: .seconds(1))
        press(app)
        if place == "resigning" { app.game?.question = .resign }
        if place == "restarting" { app.game?.question = .startAgain }
        if place == "back" { app.game?.step(-3) }
        if place == "over" { app.game?.resign() }
        if place == "hint" {
            let start = ContinuousClock.now
            app.game?.showHint()
            while app.game?.hint == .asked { try? await Task.sleep(for: .milliseconds(5)) }
            print("K|hint after \(ContinuousClock.now - start)")
            app.game?.showHint()
        }
        try? await Task.sleep(for: .seconds(1))
    }

    /// -review "e2e4 e7e5 …" opens the review of a game with those moves, against the computer, with you as
    /// White, or as Black with -side b. It ends with -result 1-0:resignation, or whatever the moves lead to.
    static var reviewMoves: String? { UserDefaults.standard.string(forKey: "review") }

    static func gameToReview(_ database: GameDatabase) async -> GameRecord? {
        guard let moves = reviewMoves else { return nil }
        let you: Side = UserDefaults.standard.string(forKey: "side") == "b" ? .black : .white
        let record = GameRecord.againstComputer(begun: .now, clock: "600+0", human: you,
                                                computer: ComputerPlayer(setting: 1067, label: 1000, pace: "natural"))
        var words = moves.split(separator: " ").map(String.init)
        let ended = game(position: nil, moves: moves).outcome
        if let result = UserDefaults.standard.string(forKey: "result") {
            words.append(result)
        } else if ended?.reason == .checkmate {
            words.append(ended?.result == .white ? "1-0:checkmate" : "0-1:checkmate")
        }
        try? await database.savePlay(of: record, log: words.joined(separator: " "), left: words.map { _ in nil }, now: nil)
        return try? await database.game(record.id)
    }

    static var startingGame: Game {
        // -position "<FEN>" and -moves "e2e4 d7d5"
        game(position: UserDefaults.standard.string(forKey: "position"), moves: UserDefaults.standard.string(forKey: "moves"))
    }

    static func game(position: String?, moves: String?) -> Game {
        var game = position.flatMap { try? Position(fen: $0) }.map { Game(start: $0) } ?? Game()
        for text in (moves ?? "").split(separator: " ") {
            guard let move = Move(uci: text), (try? game.play(move)) != nil else { break }
        }
        return game
    }
    #endif
}

#if MATEO_TEST
/// The review screen on its own, for tests: the ways into it belong to the screens that list games.
struct ReviewLauncher: View {
    let app: AppModel
    @State private var model: ReviewModel?
    @State private var closed = false

    var body: some View {
        Group {
            if let model, !closed {
                ReviewScreen(app: app, model: model) { closed = true }
            } else {
                Text(verbatim: closed ? "Closed" : "Opening")
            }
        }
        .task {
            await app.open()
            guard let database = app.database, let record = await TestHooks.gameToReview(database) else { return }
            let review = app.review(of: record)
            model = review
            if ProcessInfo.processInfo.arguments.contains("-measure-review") { await measure(review) }
        }
    }

    /// Frames and memory while the review runs on its own screen, then quits.
    private func measure(_ review: ReviewModel) async {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
        var log = FrameLog(), peak = 0.0
        let ticks = DisplayTicks()
        ticks.onTick = { log.tick(at: ticks.timestamp, period: ticks.period) }
        while review.state == .loading { try? await Task.sleep(for: .milliseconds(1)) }
        let start = ContinuousClock.now
        ticks.start()
        while review.state == .running {
            peak = max(peak, Measurement.memory)
            try? await Task.sleep(for: .milliseconds(100))
        }
        ticks.stop()
        let took = ContinuousClock.now - start
        try? await Task.sleep(for: .seconds(2))
        print("M|review, state|\(review.state)")
        print("M|review, half-moves|\(review.moveCount)")
        print("M|review, everything s|\(took.components.seconds)")
        print("M|review, late ms per second|\(String(format: "%.1f", log.latePerSecond * 1000))")
        print("M|review, longest pause ms|\(String(format: "%.1f", log.longestGap * 1000))")
        print("M|review, most memory MB|\(Int(peak))")
        print("M|review, memory after MB|\(Int(Measurement.memory))")
        fflush(stdout)
        exit(0)
    }
}

/// Plays the given moves: the first one as its first move of a game, and so on.
struct ScriptedOpponent: Opponent {
    struct Finished: Error {}
    private let moves: [Move], draws: Bool, gives: Bool

    init(_ moves: String, draws: Bool = false, gives: Bool = false) {
        self.moves = moves.split(separator: " ").compactMap { Move(uci: $0) }
        self.draws = draws
        self.gives = gives
    }

    func acceptsDraw(in game: Game) async throws -> Bool { draws }
    func resigns(in game: Game) async throws -> Bool { gives }

    func reply(to request: ReplyRequest) async throws -> Reply {
        let turn = request.game.moves.count / 2
        guard moves.indices.contains(turn) else { throw Finished() }
        return Reply(move: moves[turn], likeliest: 1)
    }
}
#endif
