import BoardUI
import ChessCore
import Engines
import Foundation
import GameSession
import Observation
import Storage

/// A game without a result, as Play lists it.
struct UnfinishedGame: Identifiable {
    let record: GameRecord
    /// nil if the saved moves can't be read.
    let state: GameState?
    var id: String { record.id }

    init(_ record: GameRecord) {
        self.record = record
        let start = record.start.map { try? Position(fen: $0) } ?? .start
        let now = record.now.flatMap { $0.count == 2 ? Clocks(white: $0[0], black: $0[1]) : nil }
        state = start.flatMap {
            try? GameState(start: $0, control: record.clock.flatMap { TimeControl($0) }, log: record.log, left: record.left, now: now)
        }
    }
}

/// Where you are in the app, your games and your settings.
@MainActor
@Observable
final class AppModel {
    enum Place { case play, newGame, game }
    enum Library {
        case opening, ready(GameDatabase), failed(DatabaseProblem)
    }

    private(set) var place = Place.play
    private(set) var library = Library.opening
    private(set) var unfinished: [UnfinishedGame] = []
    private(set) var game: GameModel?
    /// The one board. It shows the latest game on Play and grows into the game itself.
    let board = BoardController()

    var choice = NewGameChoice() { didSet { if choice != oldValue { keepChoice() } } }
    var pace = Pace.natural {
        didSet {
            guard pace != oldValue else { return }
            game?.session.pace = pace
            keep { [pace] in try await $0.set("pace", .string(pace.rawValue)) }
        }
    }
    var haptics = true { didSet { if haptics != oldValue { keep { [haptics] in try await $0.setLocal("haptics", .bool(haptics)) } } } }
    var highContrast = false {
        didSet { if highContrast != oldValue { keep { [highContrast] in try await $0.setLocal("contrast", .bool(highContrast)) } } }
    }

    @ObservationIgnored let folder: URL
    @ObservationIgnored let maia = MaiaLoader()
    @ObservationIgnored let names = Bundle.main.url(forResource: "Collection", withExtension: "sqlite").flatMap { try? OpeningNames(contentsOf: $0) }
    @ObservationIgnored private let opponent: (GameRecord, MaiaLoader) -> any Opponent
    @ObservationIgnored private let keeper: DeviceIDKeeper
    @ObservationIgnored private var keptChoice: JSON?
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var keeping: Task<Void, Never>?

    init(folder: URL = TestHooks.folder, keeper: DeviceIDKeeper = TestHooks.keeper,
         opponent: @escaping (GameRecord, MaiaLoader) -> any Opponent = TestHooks.opponent) {
        self.folder = folder
        self.keeper = keeper
        self.opponent = opponent
        board.movers = []
    }

    var database: GameDatabase? { if case .ready(let database) = library { database } else { nil } }

    // MARK: The database

    func open() async {
        if case .ready = library { return }
        library = .opening
        // Before the database, which may rebuild its lists as it opens.
        GameDatabase.listFigures.withLock { [names] figures in figures = { ListFigures($0, names: names) } }
        while true {
            do {
                let kept = keeper.read()
                let id: String? = if case .id(let id) = kept { id } else { nil }
                let database = try await GameDatabase.open(in: folder, keptDeviceID: id, hasKeychain: kept != .noKeychain)
                keeper.keep(database.deviceID)
                await TestHooks.fill(database)
                await readSettings(database)
                library = .ready(database)
                await refresh()
                return
            } catch DatabaseProblem.unavailable {
                // Before the first unlock after a restart. It's neither damaged nor empty, so the app waits.
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            } catch {
                library = .failed(error as? DatabaseProblem ?? .other("\(error)"))
                return
            }
        }
    }

    var copyDate: Date? {
        GameDatabase.lastCopy(in: folder).flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
    }

    /// Goes on without the damaged file, which is kept beside the new one.
    func replaceDamaged(withCopy: Bool) async {
        do {
            _ = try GameDatabase.setAside(in: folder)
            if withCopy { try GameDatabase.useLastCopy(in: folder) }
            await open()
        } catch {
            library = .failed(error as? DatabaseProblem ?? .other("\(error)"))
        }
    }

    func refresh() async {
        guard let database else { return }
        do {
            unfinished = try await database.unfinishedGames().map(UnfinishedGame.init)
        } catch {
            library = .failed(error as? DatabaseProblem ?? .other("\(error)"))
        }
        if game == nil { showLatest() }
    }

    /// The latest game, or the pieces set up.
    private func showLatest() {
        board.movers = []
        board.onPlay = nil
        let latest = unfinished.first { $0.state != nil }
        board.face(latest?.record.you ?? .white)
        board.follow(latest?.state?.game ?? Game())
    }

    private func readSettings(_ database: GameDatabase) async {
        reading = true
        defer { reading = false }
        keptChoice = try? await database.setting("new")
        choice = NewGameChoice(keptChoice)
        pace = (try? await database.setting("pace"))?.string.flatMap(Pace.init) ?? .natural
        haptics = (try? await database.local("haptics"))?.bool ?? true
        highContrast = (try? await database.local("contrast"))?.bool ?? false
    }

    private func keepChoice() {
        let json = choice.json(over: keptChoice)
        keptChoice = json
        keep { try await $0.set("new", json) }
    }

    private func keep(_ change: @escaping @Sendable (GameDatabase) async throws -> Void) {
        guard !reading, let database else { return }
        // One after the other, so that an older choice never replaces a newer one.
        keeping = Task { [previous = keeping] in
            await previous?.value
            try? await change(database)
        }
    }

    /// Returns once every change of a setting so far is saved.
    func finishKeeping() async { await keeping?.value }

    // MARK: Going places

    func chooseNewGame() {
        guard database != nil, place != .newGame else { return }
        Task {
            await close()
            place = .newGame
            // So that the first reply isn't late.
            _ = try? await maia.maia()
        }
    }

    func cancelNewGame() { if place == .newGame { place = .play } }

    func startGame() {
        let side = choice.side ?? (Bool.random() ? .white : .black)
        let computer = ComputerPlayer(setting: ComputerOpponent.setting(forLabel: choice.strength), label: choice.strength, pace: pace.rawValue)
        start(.againstComputer(begun: .now, clock: choice.clock?.notation, human: side, computer: computer))
    }

    func resume(_ saved: UnfinishedGame) {
        guard let state = saved.state else { return }
        open(saved.record, state)
    }

    /// Leaves the game as it is, for later. A finished one is simply closed.
    func finishLater() {
        Task {
            await close()
            place = .play
        }
    }

    /// The same choices again. A game without a result goes to Recently Deleted.
    func startAgain() {
        guard let old = game, let database else { return }
        Task {
            await old.leave()
            // Nothing is saved before the first move, so there may be nothing to put away.
            let next = try? await database.startAgain(old.record.id, begun: .now)
            guard let next = next ?? old.record.again(begun: .now) else { return }
            start(next)
        }
    }

    func delete(_ saved: UnfinishedGame) {
        guard let database else { return }
        Task {
            try? await database.setDeleted(saved.id, true)
            await refresh()
        }
    }

    private func start(_ record: GameRecord) {
        let control = record.clock.flatMap { TimeControl($0) }
        guard let start = record.start.map({ try? Position(fen: $0) }) ?? .start else { return }
        open(record, GameState(start: start, control: control))
    }

    private func open(_ record: GameRecord, _ state: GameState) {
        guard let database else { return }
        game = GameModel(record: record, state: state, board: board, pace: pace, opponent: opponent(record, maia), database: database, names: names)
        place = .game
        if isVisible { game?.enter() }
    }

    private func close() async {
        guard let game else { return }
        await game.leave()
        self.game = nil
        await refresh()
    }

    // MARK: Reviews

    /// The review of a game, for a screen to run while it's open.
    func review(of record: GameRecord) -> ReviewModel {
        let maia = maia
        return ReviewModel(record: record, database: database, names: names) {
            // Maia-3's memory goes with the engine's, unless a game still needs it.
            try await ReviewTools.device(maia: maia) { await self.restUnlessPlaying() }
        }
    }

    private func restUnlessPlaying() async {
        if game == nil { await maia.release() }
    }

    // MARK: Leaving the app

    @ObservationIgnored private var isVisible = true

    /// The app is in front again, or on the Mac some part of the window can be seen.
    func appeared() {
        isVisible = true
        game?.enter()
    }

    func disappeared() async {
        isVisible = false
        await game?.leave()
    }

    /// Gives the opponent's memory back. It's loaded again when it's needed.
    func rest() async { await maia.release() }
}
