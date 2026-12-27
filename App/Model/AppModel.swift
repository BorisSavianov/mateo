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
    enum Place { case play, newGame, game, clock }
    enum Library {
        case opening, ready(GameDatabase), failed(DatabaseProblem)
    }

    private(set) var place = Place.play
    /// Which section is behind a game.
    var section = AppSection.play
    private(set) var puzzles: PuzzlesModel?
    private(set) var progress: ProgressModel?
    /// Set by the Mac's menu and sidebar until Games has done it.
    var wantsImport = false
    var wantsSearch = false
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
    /// Whether the computer may give up a lost game (D-036).
    var computerResigns = false {
        didSet {
            guard computerResigns != oldValue else { return }
            game?.session.opponentMayResign = computerResigns
            keep { [computerResigns] in try await $0.set("resigns", .bool(computerResigns)) }
        }
    }
    var sounds = true { didSet { if sounds != oldValue { keep { [sounds] in try await $0.setLocal("sounds", .bool(sounds)) } } } }
    var haptics = true { didSet { if haptics != oldValue { keep { [haptics] in try await $0.setLocal("haptics", .bool(haptics)) } } } }
    var highContrast = false {
        didSet { if highContrast != oldValue { keep { [highContrast] in try await $0.setLocal("contrast", .bool(highContrast)) } } }
    }

    @ObservationIgnored let folder: URL
    @ObservationIgnored let engines = EngineLoaders()
    @ObservationIgnored let player = BoardSounds(files: Bundle.main.urls(forResourcesWithExtension: "wav", subdirectory: nil) ?? [])
    @ObservationIgnored let names = Bundle.main.url(forResource: "Collection", withExtension: "sqlite").flatMap { try? OpeningNames(contentsOf: $0) }
    @ObservationIgnored private let opponent: (GameRecord, EngineLoaders) -> any Opponent
    @ObservationIgnored private let hint: GameModel.HintSource?
    @ObservationIgnored private let keeper: DeviceIDKeeper
    @ObservationIgnored private var keptChoice: JSON?
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var keeping: Task<Void, Never>?

    init(folder: URL = TestHooks.folder, keeper: DeviceIDKeeper = TestHooks.keeper,
         hint: GameModel.HintSource? = TestHooks.hint,
         opponent: @escaping (GameRecord, EngineLoaders) -> any Opponent = TestHooks.opponent) {
        self.folder = folder
        self.keeper = keeper
        self.opponent = opponent
        self.hint = hint
        board.movers = []
        #if MATEO_TEST
        if let start = TestHooks.screen.flatMap(AppSection.init) { section = start }
        #endif
    }

    var database: GameDatabase? { if case .ready(let database) = library { database } else { nil } }

    // MARK: The database

    func open() async {
        if case .ready = library { return }
        library = .opening
        while true {
            do {
                let kept = keeper.read()
                let id: String? = if case .id(let id) = kept { id } else { nil }
                let database = try await GameDatabase.open(in: folder, keptDeviceID: id, hasKeychain: kept != .noKeychain)
                keeper.keep(database.deviceID)
                await TestHooks.fill(database)
                // Deleted games are gone after thirty days. There is no syncing to wait for yet.
                _ = try? await database.empty(cloudOff: true)
                await readSettings(database)
                library = .ready(database)
                openPuzzles(database)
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
        computerResigns = (try? await database.setting("resigns"))?.bool ?? false
        sounds = (try? await database.local("sounds"))?.bool ?? true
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

    /// The openings to choose from, once New game has asked for them.
    private(set) var openings: OpeningList?

    func loadOpenings() async {
        guard openings == nil, let names else { return }
        openings = await Task.detached(priority: .userInitiated) { (try? names.all()).map(OpeningList.init) }.value
    }

    // MARK: Going places

    /// To a section from anywhere, as the Mac's menu does. An open game is kept for later.
    func go(to section: AppSection) { Task { await reach(section) } }
    func importGames() { Task { await reach(.games); wantsImport = true } }
    func searchGames() { Task { await reach(.games); wantsSearch = true } }

    private func reach(_ section: AppSection) async {
        if place != .play {
            await close()
            chessClock = nil
            place = .play
        }
        if puzzles?.session != nil { await puzzles?.leave() }
        self.section = section
    }

    func chooseNewGame() {
        guard database != nil, place != .newGame else { return }
        Task {
            await close()
            place = .newGame
            // So that the first reply isn't late.
            _ = try? await engines.maia.maia()
        }
    }

    func cancelNewGame() { if place == .newGame { place = .play } }

    func startGame() {
        let side = choice.side ?? (Bool.random() ? .white : .black)
        start(.againstComputer(begun: .now, clock: choice.clock?.notation, human: side, computer: choice.computer(pace: pace)))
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
        game = GameModel(record: record, state: state, board: board, pace: pace, opponent: opponent(record, engines), database: database, names: names,
                         hint: hint ?? { [engines] in try await engines.stockfish.stockfish().hint(in: $0) })
        game?.session.opponentMayResign = computerResigns
        game?.clock.onLastSeconds = { [weak self, weak game] side in if side == game?.you { self?.hear([.tick]) } }
        if sounds { Task { [player] in await player.prepare() } }
        // Before its first move, so that the reply isn't late.
        if let computer = record.computer, computer.isStockfish || computer.style == Style.tricky.rawValue {
            Task { [engines] in _ = try? await engines.stockfish.stockfish() }
        }
        place = .game
        if isVisible { game?.enter() }
    }

    private func close() async {
        guard let game else { return }
        await game.leave()
        self.game = nil
        await engines.stockfish.release()
        await refresh()
    }

    // MARK: Puzzles

    private func openPuzzles(_ database: GameDatabase) {
        let puzzles = PuzzlesModel(collection: TestHooks.puzzles, store: DatabasePractice(database: database, now: TestHooks.now), today: { TestHooks.today })
        puzzles.hear = { [weak self] in self?.hear($0) }
        self.puzzles = puzzles
        progress = ProgressModel(database: database, patterns: TestHooks.collection.flatMap { try? PuzzlePatterns(contentsOf: $0) }, today: { TestHooks.today })
    }

    // MARK: The chess clock

    private(set) var chessClock: ClockModel?

    func openClock() {
        guard let database, chessClock == nil else { return }
        Task { [weak self] in
            let model = ClockModel((try? await database.local("clock")).flatMap(ClockModel.clock) ?? ChessClock(control: .preselected))
            model.hear = { [weak self] in self?.hear($0) }
            model.onChange = { [weak self, weak model] in
                guard let self, let model else { return }
                keep { [json = model.json] in try await $0.setLocal("clock", json) }
            }
            guard let self else { return }
            if sounds { await player.prepare() }
            chessClock = model
            place = .clock
        }
    }

    func closeClock() {
        chessClock = nil
        place = .play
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
    func hear(_ sounds: [BoardSound]) {
        guard self.sounds, !sounds.isEmpty else { return }
        Task { [player] in await player.play(sounds) }
    }

    func rest() async { await engines.release() }
}
