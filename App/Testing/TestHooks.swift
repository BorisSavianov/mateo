import ChessCore
import Foundation
import GameSession
import Storage
import SwiftUI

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

    @Sendable static func opponent(_ record: GameRecord, _ loader: MaiaLoader) -> any Opponent {
        #if MATEO_TEST
        // -replies "e7e5 b8c6" plays these moves in turn, and then fails.
        if let replies = UserDefaults.standard.string(forKey: "replies") { return ScriptedOpponent(replies) }
        #endif
        return MaiaPlayer(loader: loader, setting: record.computer?.setting ?? 1000, opening: [])
    }

    /// Puts games into a fresh database, for pictures and tests.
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
        #endif
    }

    #if MATEO_TEST
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    private static var isFresh: Bool {
        arguments.contains("-fresh") || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// The checks and the measurements use the board for two.
    static var startsOnBoard: Bool { ["-board", "-measure", "-devices", "-position"].contains { arguments.contains($0) } }

    /// -show new, game, back or over goes there first, for a picture. It takes the latest game.
    @MainActor static func show(_ app: AppModel) async {
        guard let place = UserDefaults.standard.string(forKey: "show") else { return }
        while app.database == nil { try? await Task.sleep(for: .milliseconds(50)) }
        if place == "new" { app.chooseNewGame() } else if let latest = app.unfinished.first { app.resume(latest) }
        try? await Task.sleep(for: .seconds(1))
        if place == "back" { app.game?.step(-3) }
        if place == "over" { app.game?.resign() }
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
    private let moves: [Move]

    init(_ moves: String) { self.moves = moves.split(separator: " ").compactMap { Move(uci: $0) } }

    func reply(to request: ReplyRequest) async throws -> Reply {
        let turn = request.game.moves.count / 2
        guard moves.indices.contains(turn) else { throw Finished() }
        return Reply(move: moves[turn], likeliest: 1)
    }
}
#endif
