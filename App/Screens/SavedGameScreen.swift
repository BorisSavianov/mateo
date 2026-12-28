import BoardUI
import ChessCore
import GameSession
import Storage
import SwiftUI

/// A saved game: the board with both sides around it, and a ruler to step through the moves.
struct SavedGameScreen: View {
    let app: AppModel
    let model: SavedGameModel
    let close: () -> Void
    /// Opens the analysis board with this game as far as it is shown.
    let analyse: (Position, [Move]) -> Void
    /// Told when the game has changed or was deleted.
    let changed: () -> Void
    @State private var export = TransferModel()
    @State private var deleting = false
    @FocusState private var focused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var bottom: Side { model.board.flipped ? .black : .white }

    var body: some View {
        VStack(spacing: Space.s) {
            ScreenHeader(title: LibraryWording.headline(model.line), close: close) { menu }
            content
        }
        .foregroundStyle(.ink)
        #if os(iOS)
        .modifier(ReviewCover(app: app, overSavedGame: true))
        #endif
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(keys: [.leftArrow], phases: [.down, .repeat]) { _ in model.step(-1); return .handled }
        .onKeyPress(keys: [.rightArrow], phases: [.down, .repeat]) { _ in model.step(1); return .handled }
        .confirmationDialog(Text("Delete this game?"), isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { delete() }.accessibilityIdentifier("confirm-delete")
        } message: { Text("It stays in Recently Deleted for 30 days.") }
        .fileExporter(isPresented: Binding { export.file != nil } set: { if !$0 { export.fileSaved() } }, item: export.file,
                      contentTypes: [PGNDocument.type], defaultFilename: "Mateo game") { _ in export.fileSaved() }
    }

    private var about: String {
        var parts: [String] = []
        if let opening = model.line.opening { parts.append(opening) }
        if let control = model.record.clock.flatMap({ TimeControl($0) }) { parts.append(GameWording.time(control)) }
        if model.record.begun != nil { parts.append(LibraryWording.day(model.record.begun)) }
        if model.replay.isCut { parts.append(String(localized: "The rest of this game can't be read")) }
        return parts.joined(separator: ", ")
    }

    private var menu: some View {
        MoreMenu {
            Button("Review", systemImage: "text.magnifyingglass") { app.openReview(of: model.id, overSavedGame: true) }.disabled(model.count == 0)
            Button("Turn board", systemImage: "arrow.up.arrow.down") { model.board.turn() }
            Button("Copy position (FEN)", systemImage: "doc.on.doc") { Pasteboard.copy(model.position.fen) }
            Button("Analyze from here", systemImage: "square.grid.3x3") {
                analyse(model.replay.start, Array(model.replay.moves.prefix(model.ply)))
            }
            Button("Export game", systemImage: "square.and.arrow.up") {
                if let database = app.database { export.export([model.line.id], from: database) }
            }
            if model.line.kind == .imported || model.line.kind == .devices {
                Section {
                    side("I played White", .white)
                    side("I played Black", .black)
                    side("Neither was me", nil)
                }
            }
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
        }
    }

    private func side(_ title: LocalizedStringKey, _ side: Side?) -> some View {
        Button {
            Task {
                guard let database = app.database else { return }
                try? await database.setSide(model.line.id, side)
                await model.refresh(database)
                if let side { model.board.face(side) }
                changed()
            }
        } label: {
            if model.line.you == side { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }

    private func delete() {
        Task {
            try? await app.database?.setDeleted(model.line.id, true)
            close()
        }
    }

    private func tray(_ side: Side, boardEdge: VerticalEdge?) -> Tray {
        Tray(side: side, status: model.status(side), captured: model.replay.captured(by: side, at: model.ply),
             active: model.ply < model.count && model.position.sideToMove == side, boardEdge: boardEdge, name: model.name(side))
    }

    private var ruler: some View {
        GameRuler(count: model.count, place: model.ply, lastMove: model.lastMove) { model.look(at: $0) }
    }

    private var reviewButton: some View {
        Button("Review") { app.openReview(of: model.id, overSavedGame: true) }
            .buttonStyle(MainButton())
            .disabled(model.count == 0)
            .accessibilityIdentifier("review")
    }

    private var board: some View {
        BoardView(controller: model.board, style: Self.style, use: .withoutKeys)
    }

    private var aboutText: some View {
        Text(verbatim: about)
            .font(.subheadline)
            .foregroundStyle(.soft)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("about")
    }

    #if os(macOS)
    private static let style = BoardView.Style.framed
    /// What its review found, once there is a finished one.
    @State private var review: ReviewModel?
    /// The column beside the board stands level with it.
    @State private var boardHeight: CGFloat?

    private var content: some View {
        VStack(spacing: Space.s) {
            aboutText
            if let review { reviewed(review) } else { steps }
        }
        .task(id: app.reviewsClosed) { review = await finishedReview() }
    }

    /// The review as it's stored. Nothing is worked out here.
    private func finishedReview() async -> ReviewModel? {
        guard let record = try? await app.database?.game(model.line.id), record.reviewToGoOnWith != nil else { return nil }
        let review = app.review(of: record)
        await review.pause(.you)
        await review.load()
        return review.state == .finished ? review : nil
    }

    private func reviewed(_ review: ReviewModel) -> some View {
        GeometryReader { proxy in
            let board = PinnedBoard(controller: model.board, pin: review.pin(at: model.ply), framed: true)
            VStack(alignment: .leading, spacing: Space.l) {
                if proxy.size.width > 500 { // beside each other the board is larger, even in the smallest window
                    GeometryReader { top in
                        HStack(alignment: .top, spacing: Space.xl) {
                            board.frame(maxWidth: 420)
                            ScrollView { ReviewCounts(model: review, narrow: top.size.width < 700) }
                                .scrollBounceBehavior(.basedOnSize)
                                .ruledWhileMore()
                                .frame(width: min(330, max(260, top.size.width * 0.45)))
                        }
                    }
                    graph(review, height: 150)
                } else {
                    // In a narrow window they stand one above the other, and scroll as one page.
                    ScrollView {
                        VStack(spacing: Space.l) {
                            board.frame(width: min(proxy.size.width, 260), height: min(proxy.size.width, 260))
                            ReviewCounts(model: review)
                            graph(review, height: 80)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .ruledWhileMore()
                }
                HStack(spacing: Space.m) {
                    if !review.moments.isEmpty {
                        Button("Key moments") { app.openReview(of: model.id, at: .moments) }.buttonStyle(MainButton())
                    }
                    Button("Move by move") { app.openReview(of: model.id, at: .moves) }.buttonStyle(QuietButton())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func graph(_ review: ReviewModel, height: CGFloat) -> some View {
        AdvantageGraph(chances: review.chances, count: review.moveCount + 1, marks: review.moments, place: model.ply,
                       tag: review.score(at: model.ply), height: height) { model.look(at: $0) }
    }

    private var steps: some View {
        GeometryReader { proxy in
            Group {
                if proxy.size.width > 540 { // beside each other the board is larger, even in the smallest window
                    HStack(alignment: .top, spacing: Space.l) {
                        board.layoutPriority(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                        VStack(spacing: Space.s) {
                            card(bottom.opposite)
                            MoveList(moves: model.replay.notation, place: model.ply, first: model.replay.start.sideToMove,
                                     number: model.replay.start.fullmoveNumber) { model.look(at: $0) }
                                .frame(maxHeight: .infinity)
                            card(bottom)
                            ruler
                            reviewButton
                        }
                        .frame(width: min(260, proxy.size.width * 0.4))
                        // A very small board would leave the moves no room.
                        .frame(height: boardHeight.map { max($0, Short.moves) })
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: Space.s) {
                        card(bottom.opposite)
                        board.layoutPriority(1)
                        card(bottom)
                        ruler
                        reviewButton
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func card(_ side: Side) -> some View {
        tray(side, boardEdge: nil)
    }
    #else
    private static let style = BoardView.Style.plain

    private var content: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.l) {
                    board.layoutPriority(1)
                    ScrollView {
                        VStack(spacing: Space.s) {
                            aboutText
                            tray(bottom.opposite, boardEdge: nil)
                            ruler
                            tray(bottom, boardEdge: nil)
                            if !typeSize.isAccessibilitySize { reviewButton }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(minWidth: 210)
                }
                .padding(.bottom, Space.s)
            } else {
                // With larger words the screen scrolls, so that the board keeps its size.
                // Otherwise the board gives way on a short screen, so that nothing is cut off.
                if typeSize.isAccessibilitySize {
                    // The next thing to do is held at the bottom.
                    VStack(spacing: Space.xs) {
                        ScrollView { portrait }.scrollBounceBehavior(.basedOnSize).ruledWhileMore()
                        reviewButton
                    }
                } else if typeSize > .large {
                    ScrollView { portrait.frame(minHeight: proxy.size.height, alignment: .top) }.scrollBounceBehavior(.basedOnSize)
                } else {
                    portrait.frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
    }

    private var portrait: some View {
        VStack(spacing: 0) {
            aboutText.padding(.bottom, Space.s)
            tray(bottom.opposite, boardEdge: .bottom)
            board.layoutPriority(-1)
            tray(bottom, boardEdge: .top)
            ruler.padding(.top, Space.s)
            if !typeSize.isAccessibilitySize { reviewButton.padding(.top, Space.s) }
        }
    }
    #endif
}
