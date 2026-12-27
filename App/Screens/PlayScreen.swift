import BoardUI
import Storage
import SwiftUI

/// Your latest unfinished game on the board, one press from going on, then a new game and the others.
struct PlayScreen: View {
    let app: AppModel
    let board: Namespace.ID
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsSettings = false
    @State private var showsChecks = false
    @State private var deleting: UnfinishedGame?

    var body: some View {
        content
            .foregroundStyle(Theme.text(scheme))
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
        VStack(alignment: .leading, spacing: 16) {
            title
            ScrollView { list }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    #else
    private var content: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 20) {
                    picture.padding(.vertical, 8)
                    ScrollView { VStack(alignment: .leading, spacing: 12) { title; list } }.scrollBounceBehavior(.basedOnSize)
                }
                .padding(.trailing, 16)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) { title; picture; list }
                        .padding(.horizontal, 16)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var picture: some View {
        BoardView(controller: app.board, style: .framed, use: .picture)
            .matchedGeometryEffect(id: reduceMotion ? "picture" : "board", in: board)
            .accessibilityHidden(true)
    }
    #endif

    private var title: some View {
        HStack {
            Text("Play").font(.custom(Lettering.face(weight), size: 32, relativeTo: .largeTitle)).accessibilityAddTraits(.isHeader)
            Spacer()
            #if os(iOS)
            Button { showsSettings = true } label: {
                Image(systemName: "gearshape").font(.title3).frame(width: 44, height: 44).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Settings"))
            .accessibilityIdentifier("settings")
            #endif
        }
    }

    @ViewBuilder private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch app.library {
            case .opening: ProgressView().frame(maxWidth: .infinity, minHeight: 54)
            case .failed(let problem): ProblemNote(app: app, problem: problem)
            case .ready:
                if let link = app.link, let invitation = link.session.invitation {
                    InvitationCard(link: link, invitation: invitation)
                }
                games
                if let link = app.link {
                    Divider()
                    PlaceRow(title: LinkWording.play, symbol: "macbook.and.iphone",
                             detail: link.session.isConnected ? String(localized: "Nearby") : nil) { app.openLink() }
                        .accessibilityIdentifier("play-someone")
                }
                #if os(iOS)
                Divider()
                PlaceRow(title: "Chess clock", symbol: "timer") { app.openClock() }.accessibilityIdentifier("chess-clock")
                #endif
            }
            #if MATEO_TEST && os(iOS)
            Divider()
            PlaceRow(title: "Board and checks", symbol: "checklist") { showsChecks = true }.accessibilityIdentifier("board-and-checks")
            #endif
        }
    }

    @ViewBuilder private var games: some View {
        if let latest = app.unfinished.first {
            LatestGame(app: app, saved: latest) { deleting = latest }
            PlaceRow(title: "New game", symbol: "plus") { app.chooseNewGame() }.accessibilityIdentifier("new-game")
        } else {
            Button("New game") { app.chooseNewGame() }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("new-game")
                .padding(.vertical, 12)
        }
        if app.unfinished.count > 1 {
            Text("Other unfinished games").font(.subheadline).foregroundStyle(Theme.secondary(scheme)).padding(.top, 18).padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(app.unfinished.dropFirst()) { saved in
                HStack(spacing: 4) {
                    Button { app.resume(saved) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: GameWording.title(saved))
                            Text(verbatim: GameWording.detail(saved)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                        }
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(saved.state == nil)
                    DeleteButton { deleting = saved }
                }
                Divider()
            }
        }
    }
}

private struct DeleteButton: View {
    let ask: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: ask) {
            Image(systemName: "trash").frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.secondary(scheme))
        .accessibilityLabel(Text("Delete"))
    }
}

private struct LatestGame: View {
    let app: AppModel
    let saved: UnfinishedGame
    let delete: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: GameWording.title(saved)).font(.custom(Lettering.face(weight), size: 23, relativeTo: .title3))
                Text(verbatim: GameWording.detail(saved)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            DeleteButton(ask: delete)
            Button("Continue") { app.resume(saved) }
                .buttonStyle(MainButton(wide: false))
                .disabled(saved.state == nil)
                .accessibilityIdentifier("continue")
        }
        .padding(.vertical, 8)
    }
}

/// Why your games aren't here, and what you can do.
struct ProblemNote: View {
    let app: AppModel
    let problem: DatabaseProblem
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let words = GameWording.library(problem)
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: words.title).font(.custom(Lettering.face(weight), size: 23, relativeTo: .title3)).accessibilityAddTraits(.isHeader)
            Text(verbatim: words.text).foregroundStyle(Theme.secondary(scheme))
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
        .padding(.vertical, 8)
    }
}
