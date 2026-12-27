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
    @State private var board = BoardController()
    @State private var tab = Tab.summary
    /// The position shown, after so many half-moves.
    @State private var place = 0
    /// Looking at what's there while the review isn't finished.
    @State private var browsing = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase

    /// `close` is what the button at the top does; without it the screen dismisses itself.
    init(app: AppModel, record: GameRecord, close: (() -> Void)? = nil) {
        self.init(app: app, model: app.review(of: record), close: close)
    }

    /// For what has made the review already.
    init(app: AppModel, model: ReviewModel, close: (() -> Void)? = nil) {
        self.app = app
        self.close = close
        _model = State(initialValue: model)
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
                model.resume(after: .away) // the screen had gone and is back
                board.face(model.record.you ?? .white)
                show(model.state == .finished ? 0 : model.done)
                for await _ in NotificationCenter.default.notifications(named: ProcessInfo.thermalStateDidChangeNotification) {
                    await model.temperature(ProcessInfo.processInfo.thermalState)
                }
            }
            .onChange(of: place) { show(place) }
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
            .onDisappear { putAway() }
    }

    /// Stops, saves, and gives the memory back, with the time iOS needs for that.
    private func putAway() {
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

    private func show(_ place: Int) {
        let place = min(max(place, 0), model.moveCount)
        board.follow(model.line.game(at: place))
        self.place = place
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

    private func moment(_ direction: Int) {
        let all = model.moments.map(\.place)
        if let next = direction > 0 ? all.first(where: { $0 > place }) : all.last(where: { $0 < place }) { place = next }
    }

    // MARK: Layout

    private var content: some View {
        GeometryReader { proxy in
            #if os(macOS)
            VStack(spacing: 16) {
                header
                HStack(alignment: .top, spacing: 32) {
                    ReviewBoard(controller: board, pin: model.pin(at: place), framed: true).layoutPriority(1)
                    column.frame(minWidth: 360, maxWidth: 460)
                }
            }
            .padding(EdgeInsets(top: 16, leading: 36, bottom: 24, trailing: 36))
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.leftArrow) { place -= place > 0 ? 1 : 0; return .handled }
            .onKeyPress(.rightArrow) { place += place < model.moveCount ? 1 : 0; return .handled }
            .onKeyPress(.upArrow) { moment(-1); return .handled }
            .onKeyPress(.downArrow) { moment(1); return .handled }
            #else
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 16) {
                    ReviewBoard(controller: board, pin: model.pin(at: place))
                    VStack(spacing: 8) {
                        header
                        column
                    }
                }
                .padding(.trailing, 8)
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    header.padding(.horizontal, 12)
                    if showsProgress || tab != .summary {
                        ReviewBoard(controller: board, pin: model.pin(at: place))
                    }
                    column.padding(.horizontal, 16)
                }
            }
            #endif
        }
    }

    // MARK: The header

    private var header: some View {
        HStack(spacing: 12) {
            closeButton
            if showsProgress {
                title(model.record.you == nil ? String(localized: "Reviewing the game") : String(localized: "Reviewing your game"))
                    .frame(maxWidth: .infinity)
                Color.clear.frame(width: 44, height: 1)
            } else {
                #if os(macOS)
                title(ReviewWording.headline(model.record, halfMoves: model.moveCount))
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
            .font(.custom(Lettering.face(weight), size: 19, relativeTo: .title3))
            .foregroundStyle(Theme.text(scheme))
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
    }

    private var closeButton: some View {
        Button { if let close { close() } else { dismiss() } } label: {
            #if os(macOS)
            Label("Back", systemImage: "chevron.left").frame(minHeight: 28).contentShape(.rect)
            #else
            Image(systemName: "xmark").font(.title3).frame(width: 44, height: 44).contentShape(.rect)
            #endif
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text(scheme))
        .accessibilityLabel(Text("Close"))
        .accessibilityIdentifier("close-review")
        .keyboardShortcut(.cancelAction)
    }

    private var turnButton: some View {
        Button { board.turn() } label: {
            Image(systemName: "arrow.up.arrow.down").frame(width: 28, height: 28).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text(scheme))
        .accessibilityLabel(Text("Turn board"))
    }

    private var tabNames: [(value: Tab, name: String)] {
        [(.summary, String(localized: "Summary")), (.moments, String(localized: "Key moments")), (.moves, String(localized: "All moves"))]
    }

    /// Three choices side by side, or one menu where words are too large for that.
    @ViewBuilder private var tabs: some View {
        let chosen = Binding { tab } set: { open($0) }
        if typeSize.isAccessibilitySize {
            Picker("Show", selection: chosen) {
                ForEach(tabNames, id: \.value) { Text(verbatim: $0.name).tag($0.value) }
            }
            .pickerStyle(.menu)
            .tint(Theme.text(scheme))
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("review-tabs")
        } else {
            HStack(spacing: 0) {
                ForEach(tabNames, id: \.value) { option in
                    let isChosen = option.value == tab
                    Button { chosen.wrappedValue = option.value } label: {
                        Text(verbatim: option.name)
                            .font(.custom(Lettering.face(weight), size: 16, relativeTo: .body))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(isChosen ? Theme.chosenText(scheme) : Theme.text(scheme))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(isChosen ? Theme.chosen(scheme) : .clear, in: .capsule.inset(by: 3))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                }
            }
            .background(Theme.pill(scheme), in: .capsule)
        }
    }

    // MARK: Beside or under the board

    @ViewBuilder private var column: some View {
        if showsProgress {
            ReviewProgress(model: model) { open(.moments, at: $0) } browse: { open(.summary) }
        } else {
            VStack(spacing: 8) {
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
        VStack(spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        #if !os(macOS)
                        Text(verbatim: ReviewWording.headline(model.record, halfMoves: model.moveCount))
                            .font(.custom(Lettering.face(weight), size: 30, relativeTo: .largeTitle))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("headline")
                        #endif
                        let subtitle = ReviewWording.subtitle(model.record, opening: model.opening)
                        if !subtitle.isEmpty { Text(verbatim: subtitle).foregroundStyle(Theme.secondary(scheme)) }
                    }
                    .foregroundStyle(Theme.text(scheme))
                    graph(words: true, height: 190)
                    ReviewCounts(model: model)
                    if typeSize.isAccessibilitySize { summaryButtons }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            if !typeSize.isAccessibilitySize { summaryButtons }
        }
    }

    private var summaryButtons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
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
        .padding(.bottom, 4)
    }

    private var momentsTab: some View {
        VStack(spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    graph(words: false, height: 90)
                    if model.moments.isEmpty {
                        Text("No move in this game stands out.").foregroundStyle(Theme.secondary(scheme))
                    } else {
                        MoveTitle(model: model, place: place)
                        BestLines(model: model, place: place)
                    }
                    if typeSize.isAccessibilitySize { momentButtons }
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            if !typeSize.isAccessibilitySize { momentButtons }
        }
    }

    private var momentButtons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        // Only what can be done is offered: after the last moment comes the summary again.
        return layout {
            if model.moments.contains(where: { $0.place < place }) {
                Button("Previous moment") { moment(-1) }
                    .buttonStyle(QuietButton())
                    .accessibilityIdentifier("previous-moment")
            }
            if model.moments.contains(where: { $0.place > place }) {
                Button("Next moment") { moment(1) }
                    .buttonStyle(MainButton())
                    .accessibilityIdentifier("next-moment")
            } else {
                Button("Back to summary") { open(.summary) }
                    .buttonStyle(MainButton())
                    .accessibilityIdentifier("back-to-summary")
            }
        }
        .padding(.bottom, 4)
    }

    private var movesTab: some View {
        VStack(spacing: 8) {
            #if os(macOS)
            MoveTitle(model: model, place: place)
            BestLines(model: model, place: place)
            moveList(scrolls: true)
            graph(words: false, height: 90)
            #else
            if typeSize.isAccessibilitySize {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        MoveTitle(model: model, place: place)
                        steps
                        BestLines(model: model, place: place)
                        moveList(scrolls: false)
                        graph(words: false, height: 90)
                    }
                }
            } else {
                graph(words: false, height: 70)
                MoveTitle(model: model, place: place)
                steps
                moveList(scrolls: true)
            }
            #endif
        }
    }

    private var steps: some View {
        HStack(spacing: 12) {
            Button { place -= 1 } label: { Label("Previous move", systemImage: "chevron.left").labelStyle(.iconOnly) }
                .disabled(place == 0)
                .accessibilityIdentifier("previous-move")
            Button { place += 1 } label: { Label("Next move", systemImage: "chevron.right").labelStyle(.iconOnly) }
                .disabled(place == model.moveCount)
                .accessibilityIdentifier("next-move")
        }
        .buttonStyle(QuietButton())
        .buttonRepeatBehavior(.enabled)
    }

    private func moveList(scrolls: Bool) -> some View {
        MoveList(moves: model.notation, place: place, pins: model.pins, first: model.line.start.sideToMove,
                 number: model.line.start.fullmoveNumber, scrolls: scrolls) { place = $0 }
    }
}
