import BoardUI
import ChessCore
import Engines
import Foundation
import GameSession
import Observation
import Review
import Scanning
import Storage
import Training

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
    enum Place { case play, newGame, game, clock, link, friend }
    enum Library {
        case opening, ready(GameDatabase), failed(DatabaseProblem)
    }

    private(set) var place = Place.play
    /// Which section is behind a game.
    var section = AppSection.play
    private(set) var puzzles: PuzzlesModel?
    private(set) var lessons: LessonsModel?
    let gameCenter = GameCenter()
    private(set) var progress: ProgressModel?
    /// nil in a build without iCloud.
    private(set) var sync: SyncModel?
    /// Playing someone on your other device. nil where it isn't offered.
    private(set) var link: LinkModel?
    private(set) var friend: FriendModel?
    /// The board of a game with another device that is on the screen.
    var shownLink: LinkModel? { place == .link ? link : place == .friend ? friend?.link : nil }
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
    /// Where the model for scanning is kept once you've downloaded it.
    var scanStore: ScanModelStore { ScanModelStore(folder: folder.appending(path: "Scanning", directoryHint: .isDirectory)) }
    @ObservationIgnored let engines = EngineLoaders()
    @ObservationIgnored let player = BoardSounds(files: Bundle.main.urls(forResourcesWithExtension: "wav", subdirectory: nil) ?? [])
    @ObservationIgnored let names = Bundle.main.url(forResource: "Collection", withExtension: "sqlite").flatMap { try? OpeningNames(contentsOf: $0) }
    @ObservationIgnored private let opponent: (GameRecord, EngineLoaders) -> any Opponent
    @ObservationIgnored private let hint: GameModel.HintSource?
    @ObservationIgnored private let keeper: DeviceIDKeeper
    @ObservationIgnored private let cloud: @MainActor () -> (any CloudService)?
    @ObservationIgnored private var emptying: Task<Void, Never>?
    @ObservationIgnored private var keptChoice: JSON?
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var keeping: Task<Void, Never>?

    init(folder: URL = TestHooks.folder, keeper: DeviceIDKeeper = TestHooks.keeper,
         cloud: @escaping @MainActor () -> (any CloudService)? = TestHooks.cloud, hint: GameModel.HintSource? = TestHooks.hint,
         opponent: @escaping (GameRecord, EngineLoaders) -> any Opponent = TestHooks.opponent) {
        self.folder = folder
        self.keeper = keeper
        self.cloud = cloud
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
        // Before the database, which may rebuild its lists as it opens.
        GameDatabase.listFigures.withLock { [names] figures in figures = { ListFigures($0, names: names) } }
        while true {
            do {
                try await TestHooks.trouble(in: folder)
                let kept = keeper.read()
                let id: String? = if case .id(let id) = kept { id } else { nil }
                let database = try await GameDatabase.open(in: folder, keptDeviceID: id, hasKeychain: kept != .noKeychain)
                keeper.keep(database.deviceID)
                await TestHooks.fill(database)
                await readSettings(database)
                library = .ready(database)
                openPuzzles(database)
                await refresh()
                await prepareLink(database)
                prepareFriend(database)
                await openSync(database)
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
            // The copy has an old bookmark.
            if withCopy { await sync?.getEverythingAgain() }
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
        board.face(latest?.record.played ?? .white)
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
            leaveLink()
            chessClock = nil
            place = .play
        }
        if puzzles?.session != nil { await puzzles?.leave() }
        await lessons?.leave()
        self.section = section
    }

    /// Where the next game starts, if not from the usual position. Such a game doesn't count for your strength.
    private(set) var newGameStart: Position?

    func chooseNewGame(from start: Position? = nil) {
        guard database != nil, place != .newGame else { return }
        Task {
            await close()
            newGameStart = start == .start ? nil : start
            if let rows = try? await database?.strengthRows() { strength = StrengthEstimate(rows) }
            choice.strength = choice.strength.among(NewGameChoice.Strength.all(shift: strength?.shift ?? 0))
            place = .newGame
            // So that the first reply isn't late.
            _ = try? await engines.maia.maia()
        }
    }

    /// What your counted games say, read whenever New game opens.
    private(set) var strength: StrengthEstimate?

    /// The opponent against whom you'd score about half, once ten games count (D-009).
    var fairOpponent: Int? { strength?.suggestedOpponent(among: ComputerOpponent.strengths(shift: strength?.shift ?? 0)) }

    func cancelNewGame() { if place == .newGame { place = .play } }

    func startGame() {
        let side = choice.side ?? (Bool.random() ? .white : .black)
        var choice = choice
        if newGameStart != nil { choice.opening = nil } // openings begin at the first move
        start(.againstComputer(begun: .now, start: newGameStart?.fen, clock: choice.clock?.notation, human: side,
                               computer: choice.computer(pace: pace, shift: strength?.shift ?? 0)))
        newGameStart = nil
    }

    func resume(_ saved: UnfinishedGame) {
        guard let state = saved.state else { return }
        // A game between your devices goes on only between them.
        if saved.record.kind == .devices {
            openLink()
            link?.resume(saved.id)
            return
        }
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
            if let link, link.session.isOpen, link.session.gameID == saved.id {
                link.finishLater()
                await link.session.finishWork()
            }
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
                         hint: hint ?? { [engines] in try await engines.stockfish.stockfish().hintLine(in: $0) })
        game?.session.opponentMayResign = computerResigns
        game?.clock.onLastSeconds = { [weak self, weak game] side in if side == game?.you { self?.hear([.tick]) } }
        if sounds { Task { [player] in await player.prepare() } }
        // Before its first move, so that the reply isn't late.
        if let computer = record.computer, computer.isStockfish || computer.style == Style.tricky.rawValue {
            Task { [engines] in _ = try? await engines.stockfish.stockfish() }
        }
        place = .game
        if sync?.openGame != record.id { sync?.follow(record.id) }
        if isVisible { game?.enter() }
    }

    private func close() async {
        guard let game else { return }
        await game.leave()
        self.game = nil
        sync?.follow(nil)
        await engines.stockfish.release()
        await refresh()
    }

    // MARK: Your other device

    private func prepareLink(_ database: GameDatabase) async {
        guard DeviceFeatures.areOffered, let session = try? await LinkedSession.open(database) else { return }
        let isOn = (try? await database.local("link"))?.bool ?? false
        let link = LinkModel(session: session, carrier: TestHooks.carrier(for: session), isOn: isOn)
        link.onTurnedOn = { [weak self] in self?.keep { try await $0.setLocal("link", .bool(true)) } }
        wire(link, holding: .link) { [weak self] in await self?.show(.link) }
        self.link = link
        if isVisible { link.appeared() }
        #if MATEO_TEST
        // -on link goes there, for pictures, and -on table starts a game as White too.
        if ["link", "table"].contains(TestHooks.gamesPlace) {
            openLink()
            link.turnOn()
            guard TestHooks.gamesPlace == "table" else { return }
            Task {
                while !session.isConnected { try? await Task.sleep(for: .milliseconds(50)) }
                link.side = .white
                link.invite()
            }
        }
        #endif
    }

    /// Joins a board to the rest of the app.
    private func wire(_ link: LinkModel, holding reason: HoldReason, show: @escaping @MainActor () async -> Void) {
        link.onLive = { Task { await show() } }
        link.onSaved = { [weak self, weak link] in
            Task {
                await link?.session.finishWork()
                await self?.refresh()
            }
        }
        link.onHold = { [weak self] in self?.sync?.hold($0, for: reason) }
        link.clock.onLastSeconds = { [weak self, weak link] side in if side == link?.session.human { self?.hear([.tick]) } }
    }

    private func prepareFriend(_ database: GameDatabase) {
        guard DeviceFeatures.offersFriends else { return }
        let friend = FriendModel(database: database)
        friend.onTable = { [weak self] link in self?.wire(link, holding: .friend) { await self?.show(.friend) } }
        friend.onCall = { [weak self] in Task { await self?.show(.friend) } }
        self.friend = friend
        friend.listen()
        #if MATEO_TEST
        // -on friend goes there in a pretend call, for pictures, and -on friendtable starts a game as White too.
        if ["friend", "friendtable"].contains(TestHooks.gamesPlace), TestHooks.callScript != nil {
            openFriend()
            friend.start()
            guard TestHooks.gamesPlace == "friendtable", let link = friend.link else { return }
            Task {
                while !link.session.isConnected { try? await Task.sleep(for: .milliseconds(50)) }
                link.side = .white
                link.invite()
            }
        }
        #endif
    }

    func openFriend() {
        guard friend != nil else { return }
        if sounds { Task { [player] in await player.prepare() } }
        place = .friend
    }

    func openLink() {
        guard link != nil else { return }
        if sounds { Task { [player] in await player.prepare() } }
        place = .link
    }

    /// A clock may be running there, so it comes before anything else. That is kept for later.
    private func show(_ target: Place) async {
        guard place != target else { return }
        leaveLink()
        await close()
        chessClock = nil
        if puzzles?.session != nil { await puzzles?.leave() }
        await lessons?.leave()
        if target == .friend { openFriend() } else { openLink() }
    }

    func closeLink() {
        leaveLink()
        place = .play
    }

    /// Nothing goes on there unseen: an invitation is taken back, and a game waits.
    private func leaveLink() {
        guard let link = shownLink else { return }
        if link.isWaiting { link.withdraw() }
        // A friend's game can't be gone on with later, so it goes on while you look elsewhere.
        if link.session.isOpen { if !link.isFriend { link.finishLater() } } else { link.done() }
    }

    // MARK: Puzzles

    private func openPuzzles(_ database: GameDatabase) {
        let puzzles = PuzzlesModel(collection: TestHooks.puzzles, store: DatabasePractice(database: database, now: TestHooks.now), today: { TestHooks.today },
                                   check: { [weak self] position in
            guard let lines = try await self?.judge(position, nodes: ReviewSettings().firstNodes, count: 1), let first = lines.first else {
                throw CancellationError()
            }
            return first
        })
        puzzles.onLeft = { [weak self] in await self?.restUnlessPlaying() }
        puzzles.hear = { [weak self] in self?.hear($0) }
        puzzles.onRated = { [weak self] in self?.gameCenter.rated($0) }
        self.puzzles = puzzles
        let lessons = LessonsModel(store: DatabaseLessons(database: database), check: { [weak self] position in
            guard let lines = try await self?.judge(position, nodes: ReviewSettings().firstNodes, count: 1), let first = lines.first else {
                throw CancellationError()
            }
            return first
        })
        lessons.onLeft = { [weak self] in await self?.restUnlessPlaying() }
        lessons.hear = { [weak self] in self?.hear($0) }
        self.lessons = lessons
        // A reading can open a lesson before the Learn screen has been seen.
        Task { await lessons.refresh() }
        #if !MATEO_TEST
        gameCenter.signIn()
        #endif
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

    // MARK: iCloud

    #if os(macOS)
    static let otherDevice = "iPhone"
    #else
    static let otherDevice = "Mac"
    #endif

    private func openSync(_ database: GameDatabase) async {
        guard let service = cloud() else {
            // Deleted games are gone after thirty days. With iCloud, sync sees to it.
            emptying = Task {
                repeat { _ = try? await database.empty(cloudOff: true) } while (try? await Task.sleep(for: .seconds(86_400))) != nil
            }
            return
        }
        let syncer = Syncer(database: database, service: service)
        // The real iCloud is left alone until you switch it on.
        if service is AppleCloud {
            if (try? await database.local("cloudAsked")) == nil {
                await syncer.setOn(false)
                try? await database.setLocal("cloudAsked", .bool(true))
            }
            DeviceFeatures.registerForPushes()
        }
        let sync = SyncModel(syncer: syncer, database: database, otherDevice: Self.otherDevice)
        self.sync = sync
        if isVisible { await sync.opened() }
    }

    /// Something came from the other device: the settings, the lists and the board are read again.
    func arrived() async {
        guard let database else { return }
        await finishKeeping()
        await readSettings(database)
        await puzzles?.refresh()
        await lessons?.refresh()
        await progress?.refresh()
        if let link { for record in (try? await database.linkedGames()) ?? [] { link.session.know(record.json.data) } }
        if let game { await followArrival(in: game, database) }
        await refresh()
    }

    private func followArrival(in game: GameModel, _ database: GameDatabase) async {
        await game.session.finishSaving()
        // Our own moves may have become the second version, which is then the one on the board.
        let id = sync?.openGame ?? game.savedID
        guard let record = try? await database.game(id), !record.log.isEmpty, game === self.game else { return }
        let words = sync?.notice
        if record.log != game.session.state.logText {
            guard let state = UnfinishedGame(record).state else { return }
            await game.leave()
            guard game === self.game else { return }
            open(record, state)
        }
        self.game?.notice = words
    }

    // MARK: Reviews

    /// The review of a game, for a screen to run while it's open.
    func review(of record: GameRecord) -> ReviewModel {
        let engines = engines
        return ReviewModel(record: record, database: database, names: names) {
            // Their memory comes back afterwards, unless a game still needs them.
            try await ReviewTools.device(engines) { await self.restUnlessPlaying() }
        }
    }

    /// Stockfish for something you asked for, which goes before any review. A review that ends just then gives the
    /// engine back, so it's opened once more.
    func judge(_ position: Position, nodes: Int, count: Int) async throws -> [ScoredLine] {
        func ask() async throws -> [ScoredLine] {
            try await StockfishJudge(engine: engines.stockfish.stockfish(), priority: .game).lines(of: position, count: count, nodes: nodes)
        }
        do { return try await ask() } catch EngineError.closed { return try await ask() }
    }

    /// What Take Back and Hint mean while a review or a puzzle is up, so that they never reach a game behind it.
    struct ScreenActions {
        var takeBack: @MainActor () -> Void
        var hint: @MainActor () -> Void
    }
    @ObservationIgnored var reviewActions: ScreenActions?
    /// A lesson in a sheet, over a review or a board.
    @ObservationIgnored var sheetActions: ScreenActions?
    var screenActions: ScreenActions? {
        sheetActions ?? reviewActions
            ?? puzzles?.session.map { session in ScreenActions(takeBack: { session.takeBack() }, hint: { session.showHint() }) }
            ?? lessons?.session.map { session in ScreenActions(takeBack: { session.takeBack() }, hint: { session.showHint() }) }
    }

    /// The review on the screen, over everything else.
    private(set) var openReview: ReviewModel?
    /// Goes up when a review is closed, so that the lists are read again.
    private(set) var reviewsClosed = 0

    /// Where the review on the screen begins, or nil for its summary.
    private(set) var reviewStart: ReviewScreen.Tab?
    /// The half-move it begins at, where one was asked for.
    private(set) var reviewMove: Int?

    /// On the iPhone a saved game covers the app, and its review has to cover that, or closing it closes both.
    private(set) var reviewIsOverSavedGame = false

    func openReview(of id: String, at start: ReviewScreen.Tab? = nil, move: Int? = nil, overSavedGame: Bool = false) {
        Task { [self] in
            await finishKeeping()
            await game?.session.finishSaving()
            guard openReview == nil, let record = try? await database?.game(id) else { return }
            let review = review(of: record)
            // It saves as it goes, and iCloud gets it once it ends or stops.
            review.onRunning = { [weak self] in self?.sync?.hold($0 ? id : nil, for: .review) }
            reviewStart = start
            reviewMove = move
            reviewIsOverSavedGame = overSavedGame
            openReview = review
        }
    }

    func closeReview() {
        openReview = nil
        reviewsClosed += 1
        Task {
            await restUnlessPlaying()
            // Moments you missed have become puzzles.
            await puzzles?.refresh()
        }
    }

    func restUnlessPlaying() async {
        if game == nil { await engines.release() }
    }

    // MARK: Leaving the app

    private(set) var isVisible = true

    /// The app is in front again, or on the Mac some part of the window can be seen.
    func appeared() {
        isVisible = true
        game?.enter()
        link?.appeared()
        friend?.link?.appeared()
        Task { [sync] in await sync?.opened() }
    }

    func disappeared() async {
        isVisible = false
        await game?.leave()
        await link?.left()
        await friend?.link?.left()
    }

    /// The iPhone app is no longer in front: what waits goes to iCloud in the time that's left.
    func sendAll() async { await sync?.left() }

    /// Gives the opponent's memory back. It's loaded again when it's needed.
    func hear(_ sounds: [BoardSound]) {
        guard self.sounds, !sounds.isEmpty else { return }
        Task { [player] in await player.play(sounds) }
    }

    func rest() async { await engines.release() }
}
