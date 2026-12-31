import BoardUI
import ChessCore
import Review
import Storage
import SwiftUI

/// The review of one game: its summary, its key moments and all its moves. While it's being worked out, the graph
/// grows move by move, and you can stop it and continue.
struct ReviewScreen: View {
    let app: AppModel
    private let close: (() -> Void)?

    enum Tab: Hashable { case summary, moments, moves }

    @State private var model: ReviewModel
    @State private var board: BoardController
    @State private var tab = Tab.summary
    /// The position shown, in the game or in a line of your own.
    @State private var walk: LineWalk
    /// What has been typed of a move (Mac).
    @State private var typed = TypedText()
    /// How tall the words over the list of moves are (iPhone).
    @State private var placeHeight: CGFloat = 172
    /// Looking for a better move at a key moment, or watching a line.
    @State private var better: BetterMove
    @State private var engine: EngineLines
    /// "What's the plan?" for the move shown.
    @State private var reading: ReadingModel
    /// A lesson opened from a reading.
    @State private var lesson: LessonSession?
    /// What the last move of a line of your own is.
    @State private var judge: TriedJudge
    /// Key moments whose better move you've found or seen.
    @State private var answered: Set<Int> = []
    /// Looking at what's there while the review isn't finished.
    @State private var browsing = false
    /// Goes up twice for each `!!` or `??` shown, for two taps.
    @State private var stamps = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    /// A low window or a short screen, where what is told keeps its room.
    @State private var isShort = false

    /// `close` is what the button at the top does; without it the screen dismisses itself.
    init(app: AppModel, record: GameRecord, close: (() -> Void)? = nil) {
        self.init(app: app, model: app.review(of: record), close: close)
    }

    /// For what has made the review already.
    init(app: AppModel, model: ReviewModel, close: (() -> Void)? = nil) {
        self.app = app
        self.close = close
        _model = State(initialValue: model)
        _walk = State(initialValue: LineWalk(start: model.line.start, moves: model.line.moves, variations: model.variations))
        let board = BoardController()
        _board = State(initialValue: board)
        let check: BetterMove.Check = { position in
            let lines = try await app.judge(position, nodes: ReviewSettings().firstNodes, count: 1)
            guard let first = lines.first else { throw CancellationError() }
            return first
        }
        _better = State(initialValue: BetterMove(board: board, check: check))
        _judge = State(initialValue: TriedJudge(check: check))
        _engine = State(initialValue: EngineLines { try await app.judge($0, nodes: EngineLines.nodes, count: EngineLines.count) })
        _reading = State(initialValue: ReadingModel(app: app))
    }

    /// Half-moves of the game, before any line of your own.
    private var place: Int {
        get { walk.place }
        nonmutating set { walk.go(to: newValue) }
    }

    private var showsProgress: Bool { model.state != .finished && !browsing }
    private var gameIsOn: Bool { app.place == .game && app.game?.isOver == false }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PageBackground())
            .environment(\.boardHighContrast, app.highContrast)
            .environment(\.boardHaptics, app.haptics)
            .task {
                board.movers = []
                await model.temperature(ProcessInfo.processInfo.thermalState)
                if gameIsOn { await model.pause(.game) }
                await model.load()
                begin()
                model.resume(after: .away) // the screen had gone and is back
                board.face(model.you ?? .white)
                place = model.state == .finished ? 0 : model.done
                show()
                if let start = app.reviewStart, model.state == .finished {
                    // A move that was asked for is shown as a moment where it's one.
                    if let move = app.reviewMove {
                        open(model.moments.contains { $0.place == move } ? .moments : start, at: move)
                    } else {
                        open(start, at: start == .moments ? model.moments.first?.place : 1)
                    }
                }
                for await _ in NotificationCenter.default.notifications(named: ProcessInfo.thermalStateDidChangeNotification) {
                    await model.temperature(ProcessInfo.processInfo.thermalState)
                }
            }
            #if MATEO_TEST
            .onChange(of: model.state) { _, new in if new == .finished { Task { await showForTests() } } }
            #endif
            .onChange(of: walk.path) { moved() }
            .onChange(of: pin.map { "\($0.square.name) \($0.label)" }) { stampAloud() }
            .sensoryFeedback(.impact(flexibility: .rigid), trigger: stamps) { _, _ in app.haptics }
            .onChange(of: tab) { moved() }
            .onChange(of: showsProgress) { moved() }
            .onChange(of: model.figures.key.count) { if !better.isOn { show() } }
            .onChange(of: model.variations) { walk.update(model.variations) }
            .onChange(of: judge.judged) { if !better.isOn { show() } }
            .onChange(of: better.state) { _, new in
                // A move tried or a line played takes the board.
                if new != .off && new != .trying {
                    // The numbers go with the reading, before the answer draws its own.
                    if reading.shown != nil { board.notes = nil }
                    reading.close()
                }
                if better.isAnswered { answered.insert(place); pointOut() }
            }
            .onChange(of: reading.state) {
                if !better.isOn { return show() }
                if better.state == .trying { board.notes = reading.notes }
            }
            .sheet(item: $lesson) { LessonSheet(app: app, session: $0) }
            .onChange(of: model.done) { if showsProgress { place = model.done } }
            .onChange(of: model.state) { old, new in
                if old == .running, new == .finished {
                    AccessibilityNotification.Announcement(String(localized: "Review finished")).post()
                    if !browsing { place = 0 }
                }
            }
            // A game of yours goes first.
            .onChange(of: gameIsOn) { _, on in
                if on { Task { await model.pause(.game) } } else { model.resume(after: .game) }
            }
            #if os(iOS)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { putAway() } else if phase == .active { model.resume(after: .away) }
            }
            #endif
            .onAppear { app.reviewActions = .init(takeBack: { [better] in better.takeBack() }, hint: { [better] in better.hint() }) }
            .onDisappear {
                app.reviewActions = nil
                putAway()
            }
    }

    /// Stops, saves, and gives the memory back, with the time iOS needs for that.
    private func putAway() {
        reading.close()
        better.stop()
        engine.follow(nil)
        judge.follow(nil, nil)
        #if os(iOS)
        let task = UIApplication.shared.beginBackgroundTask()
        #endif
        Task {
            await model.pause(.away)
            await model.finishSaving()
            #if os(iOS)
            UIApplication.shared.endBackgroundTask(task)
            #endif
        }
    }

    #if MATEO_TEST
    /// -show moment|answer|tried|line opens that part once the review is finished, for pictures.
    private func showForTests() async {
        let part = UserDefaults.standard.string(forKey: "show") ?? ""
        try? await Task.sleep(for: .milliseconds(200))
        let wanted = UserDefaults.standard.integer(forKey: "at")
        switch part {
        case "moment", "answer", "tried":
            open(.moments, at: wanted > 0 ? wanted : model.moments.first { model.isSlip($0.place) }?.place)
            try? await Task.sleep(for: .milliseconds(300))
            if part != "moment", let moment = model.moment(at: place) {
                better.begin(moment)
                try? await Task.sleep(for: .milliseconds(300))
                if part == "answer", let first = moment.line.first { board.play(first) } else { board.play(moment.played) }
            }
        case "moves":
            open(.moves, at: wanted)
        case "line":
            open(.moves, at: wanted)
            for _ in 0..<4 {
                try? await Task.sleep(for: .milliseconds(400))
                if let move = engine.lines.first?.moves.first ?? walk.position.legalMoves().first { board.play(move) }
            }
        default: break
        }
        try? await Task.sleep(for: .seconds(1))
        if !part.isEmpty { TestHooks.markReady() }
    }
    #endif

    /// The game has been read, so there is a line to walk along.
    private func begin() {
        let walk = LineWalk(start: model.line.start, moves: model.line.moves, variations: model.variations)
        walk.onChange = { [model] change in Task { await model.keep(change) } }
        self.walk = walk
        board.onPlay = { [better, board] move in
            if better.isOn {
                better.tried(move)
            } else {
                walk.play(move)
                // A move that isn't kept anywhere goes back.
                if board.game.position != walk.position { board.follow(walk.game) }
            }
        }
    }

    /// Another place, or another part of the review.
    private func moved() {
        reading.close()
        better.stop()
        if tab != .moves || showsProgress, walk.isInBranch { return place = place }
        show()
        engine.follow(tab == .moves && !showsProgress ? wantedLines : nil)
        judgeYourMove()
        readByItself()
        // Closed and opened again in one go, the reading looks unchanged, so nothing else would draw it.
        if reading.shown != nil { show() }
    }

    /// Whether the move shown is one to ask about: yours, or any where your side isn't known.
    private var offersPlan: Bool {
        guard place > 0, !showsProgress, tab != .summary, !walk.isInBranch else { return false }
        return model.you == nil || model.line.positions[place - 1].sideToMove == model.you
    }

    private var isReading: Bool { reading.state != .closed }

    private func readPlan(onlyIfQuiet: Bool = false) {
        reading.open(model.line.positions[place - 1], played: model.line.moves[place - 1], stored: model.figures.key[place],
                     onlyIfQuiet: onlyIfQuiet, hidesAnswer: tab == .moments && !answered.contains(place) && model.isSlip(place))
    }

    private func togglePlan() {
        guard reading.state == .closed else { return reading.close() }
        // A line or a try left on the board is taken off: the reading is about the position before your move.
        if better.state == .showing || better.verdict != nil { better.stop() }
        readPlan()
    }

    /// A slip of yours with no proven reason is read without being asked, where nothing was forced.
    private func readByItself() {
        guard offersPlan, let review = model.review, review.moves.indices.contains(place - 1), review.moves[place - 1].loss >= 5,
              model.explanation(at: place) == nil else { return }
        readPlan(onlyIfQuiet: true)
    }

    /// The last move of your own line, held against the game's where it replaces one.
    private func judgeYourMove() {
        guard tab == .moves, !showsProgress, walk.isInBranch, let move = walk.path.last else { return judge.follow(nil, nil) }
        let before = walk.path.dropLast().reduce(walk.start) { $0.applying($1) }
        var played: (move: Move, chance: Double)?
        if walk.branch.count == 1, place < model.done, let review = model.review {
            played = (walk.moves[place], review.moves[place].after)
        }
        judge.follow(before, move, played: played)
    }

    /// What is known about the move of yours that the board shows.
    private var judged: TriedJudge.Judged? {
        guard tab == .moves, walk.isInBranch, let judged = judge.judged, walk.path.last == judged.tried.move else { return nil }
        return judged
    }

    private func show() {
        if reading.shown != nil, place > 0 {
            // A reading is about the position before the move.
            board.follow(Game(start: model.line.positions[place - 1]))
            board.notes = reading.notes
            board.movers = []
            return
        }
        if tab == .moments, !showsProgress, let told = model.explanation(at: place), told.givesItAway, answered.contains(place) {
            // The sentences are about the better move, which starts from the position before.
            board.follow(Game(start: model.line.positions[place - 1]))
            board.notes = told.notes
        } else {
            // A move just made on the board is there already.
            if board.game.position != walk.position || board.game.moves.isEmpty != walk.path.isEmpty { board.follow(walk.game) }
            board.notes = tab == .moments && !showsProgress ? model.explanation(at: place)?.shown(answered: answered.contains(place)).notes : judgedNotes
        }
        board.movers = tab == .moves && !showsProgress ? [.white, .black] : []
    }

    /// The reason's numbers and arrows, or else the reply, for a poor move of your own.
    private var judgedNotes: BoardController.Notes? {
        guard let tried = judged?.tried, !tried.counts else { return nil }
        var notes = tried.reason.map(Explanation.init)?.shown(answered: false).notes ?? .init()
        if notes.arrows.isEmpty, let reply = tried.reply { notes.arrows = [reply] }
        return notes
    }

    /// You found it: the numbers belong to the position before, and most of them are still there.
    private func pointOut() {
        guard let told = model.explanation(at: place), told.givesItAway, let tried = better.verdict, tried.counts,
              told.notes.arrows.first == tried.move else { return }
        board.notes = .init(numbers: told.notes.numbers)
    }

    /// The pin of the move on the board, unless the board shows something else.
    private var pin: (square: Square, label: MoveLabel)? {
        if better.isOn { return better.pin }
        if reading.shown != nil { return nil }
        if walk.isInBranch { return judged.flatMap { judged in judged.tried.name.label.map { (judged.tried.move.to, $0) } } }
        if tab == .moments, answered.contains(place), model.explanation(at: place)?.givesItAway == true { return nil }
        return model.pin(at: place)
    }

    /// `!!`, `!` and `??` are heard and felt as they land, and the first two are celebrated on the board.
    private func stampAloud() {
        guard tab != .summary, !showsProgress, let pin else { return }
        // After the board has gone to the position, which clears what was on it.
        Task {
            switch pin.label {
            case .brilliant:
                board.celebrate(.brilliant, on: pin.square)
                app.hear([.brilliant])
                await tapTwice()
            case .strong:
                board.celebrate(.strong, on: pin.square)
                app.hear([.stamp])
                stamps += 1
            case .blunder:
                app.hear([.stamp])
                await tapTwice()
            default: break
            }
        }
    }

    private func tapTwice() async {
        stamps += 1
        try? await Task.sleep(for: .seconds(Motion.stampGap))
        stamps += 1
    }

    /// The position whose best moves aren't in the review: one between key moments, or one of your own.
    private var wantedLines: Position? {
        if walk.isInBranch { return walk.position }
        if model.figures.key[place] != nil { return nil }
        return place > 0 ? model.line.positions[place - 1] : model.line.start
    }

    private func play(_ line: [Move], from position: Position) {
        if tab == .moments { answered.insert(place) }
        better.show(line, from: position)
    }

    /// The best line of what is shown.
    private func playBest() {
        guard !showsProgress, tab != .summary else { return }
        if tab == .moments { return showAnswer() }
        if !walk.isInBranch, let line = model.figures.key[place]?.first {
            play(line.moves, from: model.line.positions[place - 1])
        } else if let line = engine.lines.first, let position = engine.position {
            play(line.moves, from: position)
        }
    }

    /// The better line of a slip, or how a good move goes on.
    private func showAnswer() {
        guard place > 0 else { return }
        let before = model.line.positions[place - 1]
        if model.isSlip(place) {
            play(model.bestLine(at: place), from: before)
        } else {
            let played = model.line.moves[place - 1]
            let line = model.figures.key[place]?.first { $0.moves.first == played }?.moves ?? model.bestLine(at: place)
            if line.first == played { play(Array(line.dropFirst()), from: before.applying(played)) }
        }
    }

    private func step(_ direction: Int) {
        if better.isOn { better.stop(); show() }
        if tab == .moves { walk.step(direction) } else { place += direction }
    }

    private func open(_ tab: Tab, at wanted: Int? = nil) {
        browsing = true
        self.tab = tab
        if let wanted {
            place = wanted
        } else if tab == .moments, !model.moments.contains(where: { $0.place == place }) {
            place = model.moments.first?.place ?? place
        }
    }

    /// Whether moves can be made here: beside the game, or looking for a better one.
    private var takesMoves: Bool { !showsProgress && (tab == .moves || better.isOn) }

    private func moment(_ direction: Int) {
        let all = model.moments.map(\.place)
        if let next = direction > 0 ? all.first(where: { $0 > place }) : all.last(where: { $0 < place }) { place = next }
    }

    // MARK: Layout

    private var content: some View {
        GeometryReader { proxy in
            #if os(macOS)
            VStack(spacing: Space.l) {
                header
                HStack(alignment: .top, spacing: Space.xxl) {
                    PinnedBoard(controller: board, pin: pin, framed: true).layoutPriority(1)
                    VStack(spacing: Space.s) {
                        column
                        if takesMoves { TypedMove(typed: typed.text, asks: true) }
                    }
                    .frame(minWidth: 360, maxWidth: 460)
                }
            }
            .padding(EdgeInsets(top: 16, leading: 36, bottom: 24, trailing: 36))
            .onChange(of: proxy.size.height < Short.screen, initial: true) { _, short in isShort = short }
            .focusable()
            .focusEffectDisabled()
            .typesMoves(typed, takes: takesMoves, step: step, escape: { board.escape() }) {
                if GameModel.play(typed: typed.text, on: board) { typed.text = "" }
            }
            .onKeyPress(.space) { playBest(); return .handled }
            .onKeyPress(.upArrow) { moment(-1); return .handled }
            .onKeyPress(.downArrow) { moment(1); return .handled }
            #else
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.l) {
                    PinnedBoard(controller: board, pin: pin)
                    VStack(spacing: Space.s) {
                        header
                        column
                    }
                }
                .padding(.trailing, Space.s)
                .padding(.vertical, Space.s)
            } else {
                VStack(spacing: Space.s) {
                    header.padding(.horizontal, Space.m)
                        .onChange(of: proxy.size.height < Short.screen, initial: true) { _, short in isShort = short }
                    if showsProgress || tab != .summary {
                        // The board first, so that it is as wide in one part of the review as in another.
                        PinnedBoard(controller: board, pin: pin).layoutPriority(2)
                    }
                    column.padding(.horizontal, Space.l)
                }
            }
            #endif
        }
    }

    // MARK: The header

    private var header: some View {
        HStack(spacing: Space.m) {
            closeButton
            if showsProgress {
                Text(model.you == nil ? "Reviewing the game" : "Reviewing your game")
                    .voice(.name)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            } else {
                #if os(macOS)
                title(ReviewWording.headline(model.record, you: model.you, halfMoves: model.moveCount))
                Spacer()
                turnButton
                tabs.frame(width: 340)
                #else
                tabs
                #endif
            }
        }
    }

    private func title(_ words: String) -> some View {
        Text(verbatim: words)
            .voice(.action)
            .foregroundStyle(.ink)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
    }

    private var closeButton: some View {
        Button { if let close { close() } else { dismiss() } } label: {
            #if os(macOS)
            Label("Back", systemImage: "chevron.left").voice(.action).frame(minHeight: 28).contentShape(.rect)
            #else
            Image(systemName: "xmark").font(.title3.weight(.heavy)).frame(width: Target.least, height: Target.least).contentShape(.rect)
            #endif
        }
        .buttonStyle(.plain)
        .foregroundStyle(.ink)
        .accessibilityLabel(Text("Close"))
        .accessibilityIdentifier("close-review")
        .keyboardShortcut(.cancelAction)
    }

    private var turnButton: some View {
        Button { board.turn() } label: {
            Image(systemName: "arrow.up.arrow.down").frame(width: 28, height: 28).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.ink)
        .accessibilityLabel(Text("Turn board"))
    }

    private var tabNames: [(value: Tab, name: String)] {
        [(.summary, String(localized: "Summary")), (.moments, String(localized: "Key moments")), (.moves, String(localized: "All moves"))]
    }

    /// Three choices side by side, or one menu where words are too large for that.
    @ViewBuilder private var tabs: some View {
        let chosen = Binding { tab } set: { open($0) }
        if typeSize.isAccessibilitySize {
            let name = tabNames.first { $0.value == tab }?.name ?? ""
            Menu {
                Picker("Show", selection: chosen) {
                    ForEach(tabNames, id: \.value) { Text(verbatim: $0.name).tag($0.value) }
                }
            } label: {
                HStack(spacing: Space.s) {
                    Text(verbatim: name).voice(.action).lineLimit(1).minimumScaleFactor(0.5)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                }
                .foregroundStyle(.ink)
                .frame(maxWidth: .infinity, minHeight: Target.least)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Show"))
            .accessibilityValue(Text(verbatim: name))
            .accessibilityIdentifier("review-tabs")
        } else {
            HStack(spacing: 0) {
                ForEach(tabNames, id: \.value) { option in
                    let isChosen = option.value == tab
                    Button { chosen.wrappedValue = option.value } label: {
                        Text(verbatim: option.name)
                            .voice(.action)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(isChosen ? .paper : .ink)
                            .padding(.horizontal, Space.xs)
                            .frame(maxWidth: .infinity, minHeight: Target.least)
                            .background(isChosen ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
                            .overlay(alignment: .leading) {
                                if option.value != tabNames.first?.value { Rectangle().fill(.ink).frame(width: Stroke.hair) }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                }
            }
            .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block) }
        }
    }

    // MARK: Beside or under the board

    @ViewBuilder private var column: some View {
        if showsProgress {
            ReviewProgress(model: model) { open(.moments, at: $0) } browse: { open(.summary) }
        } else {
            VStack(spacing: Space.s) {
                switch tab {
                case .summary: summary
                case .moments: momentsTab
                case .moves: movesTab
                }
                if model.state != .finished { ReviewStatus(model: model) }
            }
        }
    }

    private func graph(words: Bool, height: CGFloat) -> some View {
        AdvantageGraph(chances: model.chances, count: model.moveCount + 1, marks: model.moments,
                       place: tab == .summary ? nil : place, tag: model.score(at: place), words: words,
                       height: height, select: tab == .summary ? nil : { place = $0 })
    }

    private var summary: some View {
        VStack(spacing: Space.s) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        #if !os(macOS)
                        Text(verbatim: ReviewWording.headline(model.record, you: model.you, halfMoves: model.moveCount))
                            .voice(.headline)
                            .minimumScaleFactor(0.5)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("headline")
                        #endif
                        let subtitle = ReviewWording.subtitle(model.record, opening: model.opening)
                        if !subtitle.isEmpty { Text(verbatim: subtitle).foregroundStyle(.soft) }
                    }
                    .foregroundStyle(.ink)
                    graph(words: true, height: isShort ? 130 : 190)
                    ReviewCounts(model: model)
                    if typeSize.isAccessibilitySize { summaryButtons }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Space.s)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ruledWhileMore()
            if !typeSize.isAccessibilitySize { summaryButtons }
        }
    }

    private var summaryButtons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            if !model.moments.isEmpty {
                Button("Key moments") { open(.moments, at: model.moments.first?.place) }
                    .buttonStyle(MainButton())
                    .accessibilityIdentifier("open-moments")
            }
            Button("Move by move") { open(.moves, at: 1) }
                .buttonStyle(QuietButton())
                .accessibilityIdentifier("open-moves")
        }
        .padding(.bottom, Space.xs)
    }

    #if os(macOS)
    private let momentGraph: CGFloat = 90
    #else
    private let momentGraph: CGFloat = 48
    #endif

    private var isShortPhone: Bool {
        #if os(macOS)
        false
        #else
        isShort && !typeSize.isAccessibilitySize
        #endif
    }

    private var momentGraphView: some View { graph(words: false, height: momentGraph) }

    private var momentsTab: some View {
        VStack(spacing: Space.s) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s) {
                    // With the largest words the move is named first, in what little room there is.
                    if !typeSize.isAccessibilitySize { momentGraphView }
                    if model.moments.isEmpty {
                        Text("No move in this game stands out.").foregroundStyle(.soft)
                    } else {
                        momentTitle
                        if !model.moments.contains(where: { $0.place == place }) {
                            Text("Not one of the key moments.").foregroundStyle(.soft)
                        }
                        why
                    }
                    if typeSize.isAccessibilitySize { momentGraphView }
                    if typeSize.isAccessibilitySize {
                        if mainIsOnward {
                            mainTry
                            otherTries
                        } else {
                            otherTries
                            if !isTrying { onwardButton }
                        }
                    }
                }
                .padding(.vertical, Space.s)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ruledWhileMore()
            #if os(iOS)
            // On a short screen the board gives way, so that the move and why it matters can be read.
            .frame(minHeight: isShort && !typeSize.isAccessibilitySize ? Short.told : 0)
            #endif
            if !typeSize.isAccessibilitySize {
                momentButtons
            } else if mainIsOnward {
                onwardButton
            } else {
                mainTry
            }
        }
    }

    /// The move, with a way back to the moment before it.
    private var momentTitle: some View {
        HStack(alignment: .top, spacing: Space.s) {
            MoveTitle(model: model, place: place, oneLine: isShortPhone)
            if model.moments.contains(where: { $0.place < place }) {
                Button { moment(-1) } label: { Image(systemName: "chevron.left").frame(width: Target.least, height: Target.least).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.ink)
                    .accessibilityLabel(Text("Previous moment"))
                    .accessibilityIdentifier("previous-moment")
            }
            // While you're trying, the buttons below are all about the move, so the way on is up here.
            if isTrying, model.moments.contains(where: { $0.place > place }) {
                Button { moment(1) } label: { Image(systemName: "chevron.right").frame(width: Target.least, height: Target.least).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.ink)
                    .accessibilityLabel(Text("Next moment"))
                    .accessibilityIdentifier("skip-moment")
            }
        }
    }

    /// The reason, your tries, and after the answer the engine's lines.
    @ViewBuilder private var why: some View {
        let isAnswered = answered.contains(place) || !model.isSlip(place)
        if let words = better.words {
            Text(verbatim: words).foregroundStyle(.ink).accessibilityIdentifier("try-state")
        }
        if better.verdict == nil, let words = better.hintWords {
            Text(verbatim: words).voice(.name).foregroundStyle(.ink).accessibilityIdentifier("hint-words")
        }
        // A try that stays on the board has its own reason. The one about the game's move would be about another.
        // Neither stands beside a reading, whose numbers are on the board instead.
        if better.canTakeBack {
            if let told = better.explanation { ExplanationText(explanation: told, answered: false) }
        } else if reading.shown == nil, let told = model.explanation(at: place) {
            ExplanationText(explanation: told, answered: isAnswered)
        }
        if !better.canTakeBack { plan(full: isAnswered) }
        if isAnswered {
            if let often = model.howOften(at: place) {
                Text(verbatim: often).font(.subheadline).foregroundStyle(.ink).accessibilityIdentifier("how-often")
            }
            keyLines
        }
    }

    /// The button and, once asked, what the position was about.
    @ViewBuilder private func plan(full: Bool) -> some View {
        if offersPlan {
            PlanButton(isOpen: reading.state != .closed) { togglePlan() }
            PlanText(model: reading, full: full, openLesson: app.lessons.map { lessons in { lesson = lessons.make($0) } })
        }
    }

    @ViewBuilder private var keyLines: some View {
        if place > 0, let lines = model.figures.key[place] {
            let before = model.line.positions[place - 1]
            LineList(title: "Best moves here", lines: lines, start: before, oneRow: tab == .moves && isTight, point: point) { play($0, from: before) }
        }
    }

    /// The pointer is over a line: its first move, where it can be played from what the board shows.
    private func point(_ move: Move?) {
        guard !better.isOn, reading.shown == nil else { return }
        guard let move else { return show() }
        board.notes = .init(arrows: [move])
    }

    private var momentButtons: some View {
        HStack(spacing: Space.m) {
            mainTry
            otherTries
            if !isTrying { onwardButton }
        }
        .padding(.bottom, Space.xs)
    }

    /// The main button is the next thing to do: find the move, and once that's done go on.
    private var mainIsOnward: Bool { answered.contains(place) || model.moments.isEmpty }

    /// A try is under way, and not yet found.
    private var isTrying: Bool { better.isOn && !mainIsOnward }

    /// The first thing to do about the move.
    @ViewBuilder private var mainTry: some View {
        if model.moments.isEmpty {
            EmptyView()
        } else if !model.isSlip(place) {
            if mainIsOnward {
                Button("Play it out") { showAnswer() }.buttonStyle(QuietButton()).accessibilityIdentifier("play-out")
            } else {
                Button("Play it out") { showAnswer() }.buttonStyle(MainButton()).accessibilityIdentifier("play-out")
            }
        } else if mainIsOnward {
            Button("Show me") { showAnswer() }.buttonStyle(QuietButton()).accessibilityIdentifier("show-me")
        } else if !better.isOn {
            Button { if let moment = model.moment(at: place) { better.begin(moment) } } label: {
                // On the narrowest iPhone, and with the largest words, they give way a little rather than break.
                Text("Find a better move").lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, -Space.m)
            }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("find-better")
        } else if better.canTakeBack {
            Button { better.takeBack() } label: { Text("Take back").lineLimit(1).minimumScaleFactor(0.5) }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("take-back-try")
        } else if better.canHint {
            hintButton.buttonStyle(MainButton())
        } else {
            Button("Show me") { showAnswer() }.buttonStyle(MainButton()).accessibilityIdentifier("show-me")
        }
    }

    /// What else there is while you're trying.
    @ViewBuilder private var otherTries: some View {
        if isTrying, model.isSlip(place) {
            if better.canTakeBack, better.canHint { hintButton.buttonStyle(QuietButton()) }
            if better.canTakeBack || better.canHint {
                Button { showAnswer() } label: { Text("Show me").lineLimit(1).minimumScaleFactor(0.5) }
                    .buttonStyle(QuietButton())
                    .accessibilityIdentifier("show-me")
            }
        }
    }

    @ViewBuilder private var hintButton: some View {
        if let title = HintLadder.button(after: better.hints?.rung ?? 0) {
            Button { better.hint() } label: { Text(title).lineLimit(1).minimumScaleFactor(0.5) }
                .accessibilityIdentifier("hint")
        }
    }

    @ViewBuilder private var onwardButton: some View {
        if mainIsOnward { onward.buttonStyle(MainButton()) } else { onward.buttonStyle(QuietButton()) }
    }

    /// After the last moment comes the summary again.
    @ViewBuilder private var onward: some View {
        if model.moments.contains(where: { $0.place > place }) {
            Button("Next moment") { moment(1) }.accessibilityIdentifier("next-moment")
        } else {
            Button("Back to summary") { open(.summary) }.accessibilityIdentifier("back-to-summary")
        }
    }

    /// Whether the lines have to do with one row each.
    private var isTight: Bool {
        #if os(macOS)
        false
        #else
        !typeSize.isAccessibilitySize
        #endif
    }

    private var movesTab: some View {
        VStack(spacing: Space.s) {
            #if os(macOS)
            placeTitle
            lines
            // Rules say where the list scrolls: a row may be half under either.
            Rule()
            moveList(scrolls: true)
            Rule()
            graph(words: false, height: 90)
            #else
            if typeSize.isAccessibilitySize {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        placeTitle
                        steps
                        lines
                        moveList(scrolls: false)
                        graph(words: false, height: 90)
                    }
                }
            } else {
                graph(words: false, height: 48)
                // As tall as its words. Where there's no room for two rows of moves, the third line scrolls out.
                ScrollView {
                    VStack(spacing: Space.s) {
                        HStack(spacing: Space.s) {
                            placeTitle
                            steps.frame(width: 112)
                        }
                        lines
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { placeHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .ruledWhileMore()
                // A reading is long: it takes the list's room and scrolls, and the board keeps its size.
                .frame(minHeight: isReading ? 0 : max(placeHeight - 48, 0), maxHeight: isReading ? .infinity : placeHeight)
                .layoutPriority(isReading ? 0 : 1)
                if !isReading { moveList(scrolls: true).frame(minHeight: 60) }
            }
            #endif
        }
    }

    /// The game's move, or that this is a line of your own.
    @ViewBuilder private var placeTitle: some View {
        if walk.isInBranch {
            HStack(spacing: Space.s) {
                Text("Your line")
                    .voice(.name)
                    .foregroundStyle(.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("move-title")
                Button { walk.remove(walk.path) } label: { Image(systemName: "trash").frame(width: Target.least, height: Target.least).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.ink)
                    .accessibilityLabel(Text("Remove this move"))
                    .accessibilityIdentifier("remove-line")
            }
        } else {
            MoveTitle(model: model, place: place)
        }
    }

    @ViewBuilder private var lines: some View {
        plan(full: true)
        if !walk.isInBranch, model.figures.key[place] != nil {
            keyLines
        } else {
            if walk.isInBranch { yourMove }
            EngineLinesView(title: walk.isInBranch || place == 0 ? "Best moves next" : "Best moves here", engine: engine, oneRow: isTight, point: point, play: play)
        }
    }

    @ViewBuilder private var yourMove: some View {
        if let judged {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    if let label = judged.tried.name.label { Pin(label: label, size: 28).alignmentGuide(.firstTextBaseline) { $0.height * 0.75 } }
                    Text(verbatim: CoachWording.title(judged.tried, before: judged.before)).voice(.name).foregroundStyle(.ink)
                        .accessibilityIdentifier("your-move")
                }
                if let reason = judged.tried.reason { ExplanationText(explanation: Explanation(reason), answered: false) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var steps: some View {
        HStack(spacing: Space.s) {
            Button { step(-1) } label: { Label("Previous move", systemImage: "chevron.left").labelStyle(.iconOnly) }
                .disabled(!walk.canStepBack)
                .accessibilityIdentifier("previous-move")
            Button { step(1) } label: { Label("Next move", systemImage: "chevron.right").labelStyle(.iconOnly) }
                .disabled(!walk.canStepOn)
                .accessibilityIdentifier("next-move")
        }
        .buttonStyle(QuietButton())
        .buttonRepeatBehavior(.enabled)
    }

    private func moveList(scrolls: Bool) -> some View {
        MoveList(moves: model.notation, place: place, pins: model.pins, first: model.line.start.sideToMove,
                 number: model.line.start.fullmoveNumber, walk: walk, scrolls: scrolls) { place = $0 }
    }
}
