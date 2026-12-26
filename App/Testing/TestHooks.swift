import ChessCore
import Foundation
import GameSession
import Storage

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
