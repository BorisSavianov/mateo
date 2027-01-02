import BoardUI
import Storage
import SwiftUI

/// Your latest unfinished game on the board, one press from going on, then a new game and the others.
struct PlayScreen: View {
    let app: AppModel
    let board: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsSettings = false
    @State private var showsChecks = false
    @State private var deleting: UnfinishedGame?

    var body: some View {
        content
            .foregroundStyle(.ink)
            .confirmationDialog(Text("Delete this game?"), isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } },
                                titleVisibility: .visible, presenting: deleting) { game in
                Button("Delete", role: .destructive) { app.delete(game) }.accessibilityIdentifier("confirm-delete")
            } message: { Text(verbatim: GameWording.detail($0)) }
            #if os(iOS)
            .sheet(isPresented: $showsSettings) { SettingsScreen(app: app) }
            #endif
            #if MATEO_TEST && os(iOS)
            .task { if TestHooks.wants(sheet: "settings") || TestHooks.wants(sheet: "about") { showsSettings = true } }
            #endif
            #if MATEO_TEST && os(iOS)
            .fullScreenCover(isPresented: $showsChecks) { ChecksScreen() }
            #endif
    }

    #if os(macOS)
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            Rule(thickness: Stroke.block)
            ScrollView { VStack(alignment: .leading, spacing: 0) { standing; list } }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    #else
    private var content: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.l) {
                    picture.padding(.vertical, Space.s).padding(.leading, Space.margin)
                    ScrollView { VStack(alignment: .leading, spacing: 0) { title; standing; list } }.scrollBounceBehavior(.basedOnSize)
                }
                .padding(.trailing, Space.margin)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        title.padding(.horizontal, Space.margin)
                        standing.padding(.horizontal, Space.margin)
                        // Small enough that the button and the other ways to play fit under it.
                        if !(typeSize.isAccessibilitySize && proxy.size.height < Short.smallest) { picture(proxy.size) }
                        list.padding(.horizontal, Space.margin)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    /// As wide as the button under it, where there is height for that. With very large words it is
    /// smaller, so that the button is in view.
    private func picture(_ space: CGSize) -> some View {
        let most = space.height * (typeSize.isAccessibilitySize ? 0.25 : 0.5)
        return picture.frame(maxWidth: .infinity).frame(maxHeight: min(space.width - 2 * Space.margin, most))
            .padding(.top, Space.s)
    }

    private var picture: some View {
        BoardView(controller: app.board, style: .framed, use: .picture)
            .matchedGeometryEffect(id: reduceMotion ? "picture" : "board", in: board)
            .accessibilityHidden(true)
    }
    #endif

    private var title: some View {
        HStack {
            Text("Play").voice(.title).accessibilityAddTraits(.isHeader)
            Spacer()
            #if os(iOS)
            Button { showsSettings = true } label: {
                Image(systemName: "gearshape.fill").font(.title3).frame(width: Target.least, height: Target.least).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.ink)
            .accessibilityLabel(Text("Settings"))
            .accessibilityIdentifier("settings")
            #endif
        }
    }

    /// Whose move it is in your latest game, said large above its board.
    @ViewBuilder private var standing: some View {
        if case .ready = app.library, let latest = app.unfinished.first {
            LatestGame(saved: latest) { deleting = latest }
        }
    }

    @ViewBuilder private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch app.library {
            case .opening: ProgressView().frame(maxWidth: .infinity, minHeight: Target.bar)
            case .failed(let problem): ProblemNote(app: app, problem: problem)
            case .ready:
                ForEach([app.link, app.friend?.link].compactMap { $0 }, id: \.other) { link in
                    if let invitation = link.session.invitation { InvitationCard(link: link, invitation: invitation) }
                }
                games
                if let link = app.link {
                    PlaceRow(title: LinkWording.play,
                             detail: link.session.isConnected ? String(localized: "Nearby") : nil) { app.openLink() }
                        .accessibilityIdentifier("play-someone")
                }
                if let friend = app.friend {
                    PlaceRow(title: "Play a friend",
                             detail: friend.link == nil ? nil : String(localized: "In a call")) { app.openFriend() }
                        .accessibilityIdentifier("play-friend")
                }
                #if os(iOS)
                PlaceRow(title: "Chess clock") { app.openClock() }.accessibilityIdentifier("chess-clock")
                #endif
                others
            }
            #if MATEO_TEST && os(iOS)
            PlaceRow(title: "Board and checks") { showsChecks = true }.accessibilityIdentifier("board-and-checks")
            #endif
        }
    }

    @ViewBuilder private var games: some View {
        if let latest = app.unfinished.first {
            Button("Continue") { app.resume(latest) }
                .buttonStyle(MainButton())
                .disabled(latest.state == nil)
                .accessibilityIdentifier("continue")
                .padding(.vertical, Space.m)
            PlaceRow(title: "New game") { app.chooseNewGame() }.accessibilityIdentifier("new-game")
        } else {
            Button("New game") { app.chooseNewGame() }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("new-game")
                .padding(.vertical, Space.m)
        }
    }

    @ViewBuilder private var others: some View {
        if app.unfinished.count > 1 {
            Text("Other unfinished games").font(.subheadline).foregroundStyle(.soft).padding(.top, Space.l).padding(.bottom, Space.xs)
                .accessibilityAddTraits(.isHeader)
            ForEach(app.unfinished.dropFirst()) { saved in
                HStack(spacing: Space.xs) {
                    Button { app.resume(saved) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: GameWording.title(saved)).voice(.action)
                            Text(verbatim: GameWording.detail(saved)).font(.subheadline).foregroundStyle(.soft)
                        }
                        .frame(maxWidth: .infinity, minHeight: Target.bar, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(saved.state == nil)
                    DeleteButton { deleting = saved }
                }
                .overlay(alignment: .bottom) { Rule() }
            }
        }
    }
}

private struct DeleteButton: View {
    let ask: () -> Void

    var body: some View {
        Button(action: ask) {
            Image(systemName: "trash").frame(width: Target.least, height: Target.least).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.soft)
        .accessibilityLabel(Text("Delete"))
    }
}

/// "Your move." over the board of your latest game, and who it is against.
private struct LatestGame: View {
    let saved: UnfinishedGame
    let delete: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let title = GameWording.title(saved)
        let yours = saved.state.map { $0.game.position.sideToMove == (saved.record.played ?? .white) } ?? false
        VStack(alignment: .leading, spacing: 0) {
            // The words have the whole width, and shrink before they break.
            Text(verbatim: Tray.sentence(title))
                .voice(.headline)
                .foregroundStyle(yours ? .hot : .ink)
                .minimumScaleFactor(0.5)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .accessibilityLabel(Text(verbatim: title))
            HStack(spacing: Space.s) {
                Text(verbatim: GameWording.detail(saved)).font(.subheadline).foregroundStyle(.soft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                DeleteButton(ask: delete)
            }
        }
        .padding(.top, Space.s)
        .accessibilityElement(children: .contain)
    }
}

/// Why your games aren't here, and what you can do.
struct ProblemNote: View {
    let app: AppModel
    let problem: DatabaseProblem

    var body: some View {
        let words = GameWording.library(problem)
        VStack(alignment: .leading, spacing: Space.m) {
            Stamp(mark: "?!", voice: .headline)
            Text(verbatim: words.title).voice(.name).accessibilityAddTraits(.isHeader)
            Text(verbatim: words.text).foregroundStyle(.soft)
            if problem == .damaged {
                if let date = app.copyDate {
                    Button("Use the copy from \(date.formatted(date: .abbreviated, time: .omitted))") { Task { await app.replaceDamaged(withCopy: true) } }
                        .buttonStyle(MainButton())
                }
                Button("Start without old games") { Task { await app.replaceDamaged(withCopy: false) } }
                    .buttonStyle(QuietButton())
            } else if problem != .newer {
                Button("Try again") { Task { await app.open() } }.buttonStyle(QuietButton())
            }
        }
        .padding(.vertical, Space.s)
    }
}
