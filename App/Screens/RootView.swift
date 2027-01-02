import BoardUI
import SwiftUI

/// Play, a new game, or the game itself. The board is one and the same on all of them.
struct RootView: View {
    let app: AppModel
    @Namespace private var board
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How tall the board is on the Mac, so that the column beside it is level with it.
    @State private var boardHeight: CGFloat?

    var body: some View {
        content
            #if os(iOS)
            .modifier(RoomForWindowButtons())
            #endif
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PageBackground())
            .environment(\.boardHighContrast, app.highContrast)
            .environment(\.boardHaptics, app.haptics)
            .onChange(of: app.puzzles?.board.feedback) { _, new in if app.puzzles?.session != nil, let new { app.hear(BoardSound.heard(for: new.kind)) } }
            .onChange(of: app.lessons?.session?.board.feedback) { _, new in if let new { app.hear(BoardSound.heard(for: new.kind)) } }
            .onChange(of: app.board.feedback) { _, new in if app.place == .game, let new { app.hear(BoardSound.heard(for: new.kind)) } }
            .onChange(of: app.link?.board.feedback) { _, new in if app.place == .link, let new { app.hear(BoardSound.heard(for: new.kind)) } }
            .onChange(of: app.friend?.link?.board.feedback) { _, new in if app.place == .friend, let new { app.hear(BoardSound.heard(for: new.kind)) } }
            .onChange(of: app.sync?.arrivals) { old, _ in if old != nil { Task { await app.arrived() } } }
            .task { await app.open() }
            #if os(iOS)
            .modifier(ReviewCover(app: app, overSavedGame: false))
            #endif
    }

    /// From the end of a lesson to its puzzles.
    private func practise(_ theme: String) {
        Task {
            await app.lessons?.leave()
            await app.puzzles?.practise(theme)
        }
    }

    #if os(macOS)
    private var content: some View {
        ZStack {
            // What is behind a review stays as it was, and can't be reached until you're back.
            places.opacity(app.openReview == nil ? 1 : 0).disabled(app.openReview != nil).accessibilityHidden(app.openReview != nil)
            if let review = app.openReview {
                ReviewScreen(app: app, model: review) { app.closeReview() }.id(ObjectIdentifier(review))
            }
        }
        .background(WindowWatcher { visible in
            Task { if visible { app.appeared() } else { await app.disappeared() } }
        })
    }

    @ViewBuilder private var places: some View {
        if let puzzles = app.puzzles, let session = puzzles.session {
            PuzzleScreen(puzzles: puzzles, session: session).id(ObjectIdentifier(session))
                .padding(EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 20))
        } else if let lessons = app.lessons, let session = lessons.session {
            LessonScreen(session: session, practise: { practise($0) }) { Task { await lessons.leave() } }.id(ObjectIdentifier(session))
                .padding(EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 20))
        } else {
            HStack(spacing: 0) {
                if app.place == .play { Sidebar(app: app) }
                if app.place == .link, let link = app.link {
                    LinkScreen(app: app, link: link)
                        .padding(EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 36))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if app.place == .friend, let friend = app.friend {
                    FriendScreen(app: app, friend: friend)
                        .padding(EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 36))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if app.place != .play || app.section == .play {
                    playing
                } else {
                    SectionScreen(app: app, section: app.section)
                        .padding(app.section == .games ? EdgeInsets() : EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 20))
                }
            }
        }
    }

    private var playing: some View {
        // Level at the top: a small board stands beside its title, not halfway down the column.
        HStack(alignment: .top, spacing: Space.xxl) {
            BoardView(controller: app.board, style: .framed, use: app.place == .game ? .withoutKeys : .picture)
                .layoutPriority(1)
                .accessibilityHidden(app.place != .game)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
            Group {
                switch app.place {
                case .play: PlayScreen(app: app, board: board)
                case .newGame: NewGameScreen(app: app)
                case .clock, .link, .friend: EmptyView() // the iPhone's, and screens of their own
                case .game: if let game = app.game { GameScreen(app: app, game: game, board: board).id(ObjectIdentifier(game)) }
                }
            }
            .frame(minWidth: app.place == .play ? 280 : 336, maxWidth: 420)
            // Play and a new game have more to show than a small board is tall. A game's trays stay level with it.
            .frame(minHeight: boardHeight, maxHeight: app.place == .game ? boardHeight : boardHeight.map { max($0, Short.column) })
        }
        .padding(EdgeInsets(top: 24, leading: 36, bottom: 30, trailing: 36))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) { if let game = app.game { GameHeader(app: app, game: game) } }
        .typesMoves(app.place == .game ? app.game : nil)
    }
    #else
    private var content: some View {
        ZStack {
            switch app.place {
            case .play:
                // A session takes the tab bar's place, so that nothing behind it can be reached.
                if let puzzles = app.puzzles, let session = puzzles.session {
                    PuzzleScreen(puzzles: puzzles, session: session).id(ObjectIdentifier(session)).transition(.opacity)
                } else if let lessons = app.lessons, let session = lessons.session {
                    LessonScreen(session: session, practise: { practise($0) }) { Task { await lessons.leave() } }
                        .id(ObjectIdentifier(session)).transition(.opacity)
                } else {
                    sections.transition(.opacity)
                }
            case .newGame:
                NewGameScreen(app: app).padding(.horizontal, Space.l).frame(maxWidth: 560).transition(.opacity)
            case .game:
                if let game = app.game { GameScreen(app: app, game: game, board: board).id(ObjectIdentifier(game)).transition(.opacity) }
            case .clock:
                if let clock = app.chessClock { ClockScreen(app: app, model: clock).transition(.opacity) }
            case .link:
                if let link = app.link { LinkScreen(app: app, link: link).transition(.opacity) }
            case .friend:
                if let friend = app.friend { FriendScreen(app: app, friend: friend).transition(.opacity) }
            }
        }
        .animation(.easeInOut(duration: Motion.fade), value: app.puzzles?.session.map(ObjectIdentifier.init))
        .animation(.easeInOut(duration: Motion.fade), value: app.lessons?.session.map(ObjectIdentifier.init))
        .animation(reduceMotion ? .easeInOut(duration: Motion.fade) : .smooth(duration: Motion.screen), value: app.place)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: app.appeared()
            case .inactive: Task { await app.disappeared() }
            case .background: leave()
            @unknown default: break
            }
        }
    }

    private var sections: some View {
        TabView(selection: Bindable(app).section) {
            ForEach(AppSection.main) { section in
                Tab(value: section) {
                    Group {
                        if section == .play { PlayScreen(app: app, board: board) } else { SectionScreen(app: app, section: section) }
                    }
                    .background(PageBackground())
                } label: {
                    Label { Text(section.name) } icon: { Image(systemName: section.symbol) }
                }
                .accessibilityIdentifier("section-\(section.rawValue)")
            }
        }
        .tint(Tone.hot.color(scheme))
    }

    /// The game is saved within the time iOS always gives. Asking for more makes sure of it.
    private func leave() {
        let task = UIApplication.shared.beginBackgroundTask()
        Task {
            await app.disappeared()
            await app.rest()
            await app.sendAll()
            UIApplication.shared.endBackgroundTask(task)
        }
    }
    #endif
}

#if os(iOS)
/// The review over everything else.
struct ReviewCover: ViewModifier {
    let app: AppModel
    let overSavedGame: Bool

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: Binding { app.openReview != nil && app.reviewIsOverSavedGame == overSavedGame }
                                set: { if !$0 { app.closeReview() } }) {
            if let review = app.openReview { ReviewScreen(app: app, model: review) { app.closeReview() }.modifier(RoomForWindowButtons()) }
        }
    }
}
#endif

#if os(macOS)
import AppKit

/// Beside the window's own buttons: back to Play, and the opening's name.
private struct GameHeader: View {
    let app: AppModel
    let game: GameModel

    var body: some View {
        HStack(spacing: Space.l) {
            Button { app.finishLater() } label: {
                HStack(spacing: Space.xs) { Image(systemName: "chevron.left"); Text("Play") }.voice(.action).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.soft)
            if let opening = game.opening {
                Text(verbatim: opening).voice(.action).foregroundStyle(.ink)
            }
        }
        .padding(.leading, Space.windowButtons)
        .frame(height: 40)
        .ignoresSafeArea()
    }
}

/// Tells whether any part of the window can be seen (A-043).
private struct WindowWatcher: NSViewRepresentable {
    let changed: @MainActor (Bool) -> Void

    final class Watcher: NSView {
        var changed: (@MainActor (Bool) -> Void)?
        private var visible: Bool?

        override func viewDidMoveToWindow() {
            NotificationCenter.default.removeObserver(self)
            guard let window else { return tell(false) }
            NotificationCenter.default.addObserver(self, selector: #selector(look), name: NSWindow.didChangeOcclusionStateNotification, object: window)
            NotificationCenter.default.addObserver(self, selector: #selector(closing), name: NSWindow.willCloseNotification, object: window)
        }

        @objc private func look() { tell(window?.occlusionState.contains(.visible) == true) }
        @objc private func closing() { tell(false) }

        private func tell(_ now: Bool) {
            guard now != visible else { return }
            visible = now
            changed?(now)
        }
    }

    func makeNSView(context: Context) -> Watcher {
        let view = Watcher()
        view.changed = changed
        return view
    }

    func updateNSView(_ view: Watcher, context: Context) { view.changed = changed }
}
#endif
