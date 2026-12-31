import BoardUI
import ChessCore
import Storage
import SwiftUI

/// The analysis board: set up a position, play both sides, and add it to Games. A switch shows the engine's best lines.
struct AnalysisScreen: View {
    let app: AppModel
    /// Whether to show the board you left open.
    private let restores: Bool
    private let close: (() -> Void)?
    /// After a scan: takes another photo.
    private let newPhoto: (() -> Void)?
    @State private var model: AnalysisModel
    @State private var sheet: Sheet?
    @State private var added = false
    /// Off each time the board is opened (D-048).
    @State private var showsEngine = false
    @State private var engine: EngineLines
    /// "What's the plan?" for the position on the board.
    @State private var reading: ReadingModel
    /// A lesson opened from a reading.
    @State private var lesson: LessonSession?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private enum Sheet: Identifiable {
        case fen, add
        var id: Self { self }
    }

    init(app: AppModel, model: AnalysisModel? = nil, restores: Bool = true, newPhoto: (() -> Void)? = nil, close: (() -> Void)? = nil) {
        self.app = app
        self.restores = restores
        self.close = close
        self.newPhoto = newPhoto
        _model = State(initialValue: model ?? AnalysisModel())
        _engine = State(initialValue: EngineLines { try await app.judge($0, nodes: EngineLines.nodes, count: EngineLines.count) })
        _reading = State(initialValue: ReadingModel(app: app))
    }

    var body: some View {
        Group {
            if model.setup != nil {
                SetupScreen(model: model, newPhoto: newPhoto) {
                    // A scan that isn't wanted leaves nothing behind.
                    if model.setup?.isScanned == true, let close { close() } else { model.setup = nil }
                }
            } else {
                #if os(macOS)
                content
                #else
                VStack(spacing: Space.s) {
                    header
                    content
                }
                #endif
            }
        }
        .foregroundStyle(.ink)
        .onChange(of: showsEngine) { _, on in
            engine.follow(on ? model.position : nil)
            if !on { giveBack() }
        }
        .onChange(of: model.position) { _, position in
            reading.close()
            if showsEngine { engine.follow(position) }
        }
        .onChange(of: reading.state) { model.board.notes = reading.notes }
        .sheet(item: $lesson) { LessonSheet(app: app, session: $0) }
        .onChange(of: app.isVisible) { _, visible in engine.follow(visible && showsEngine ? model.position : nil) }
        .onDisappear {
            reading.close()
            engine.follow(nil)
            if showsEngine { giveBack() }
        }
        .task(id: app.database != nil) {
            guard restores, let database = app.database else { return }
            await model.restore(database)
            #if MATEO_TEST
            if TestHooks.gamesPlace == "setup" { model.beginSetup() }
            if TestHooks.wants(sheet: "fen") { sheet = .fen }
            if TestHooks.wants(sheet: "add") { sheet = .add }
            #endif
        }
        // Pressing a move in a line moves only the walk.
        .onChange(of: model.path) { model.show() }
        .onChange(of: model.kept) {
            added = false
            if let database = app.database { Task { await model.keep(database) } }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .fen: FENSheet(model: model)
            case .add: AddSheet(app: app, model: model) { added = true }
            }
        }
    }

    private var header: some View {
        ScreenHeader(title: String(localized: "Analysis board"), close: close) { menu }
    }

    private var menu: some View {
        MoreMenu {
            Button("Turn board", systemImage: "arrow.up.arrow.down") { model.board.turn() }
            Button("Set up a position", systemImage: "square.grid.3x3") { model.beginSetup() }
            Button("Copy position (FEN)", systemImage: "doc.on.doc") { Pasteboard.copy(model.position.fen) }
            Button("Remove what follows", systemImage: "scissors") { model.removeWhatFollows() }.disabled(!model.canRemoveWhatFollows)
            Button("New board", systemImage: "arrow.counterclockwise") { model.load(.start) }
        }
    }

    private func giveBack() { Task { await app.restUnlessPlaying() } }

    /// The switch, and the lines under it. Pressing a line plays its first move.
    private var engineLines: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Toggle("Engine", isOn: $showsEngine).toggleStyle(.switch).tint(Tone.hot.color(scheme)).voice(.action).frame(minHeight: Target.least).accessibilityIdentifier("engine-switch")
                .padding(.trailing, Space.xs) // the switch draws a little past its own edge
            if showsEngine {
                EngineLinesView(title: "Best moves", engine: engine, oneRow: !typeSize.isAccessibilitySize, point: point) { line, _ in
                    if let first = line.first { model.board.play(first) }
                }
            }
        }
    }

    private func point(_ move: Move?) { model.board.notes = move.map { .init(arrows: [$0]) } ?? reading.notes }

    /// Nothing to plan where nobody can move.
    @ViewBuilder private var planButton: some View {
        if !model.position.legalMoves().isEmpty {
            PlanButton(isOpen: reading.state != .closed, closing: "Hide the plan") {
                if reading.state == .closed { reading.open(model.position, played: nil, stored: nil) } else { reading.close() }
            }
        }
    }

    private var planText: some View {
        PlanText(model: reading, openLesson: app.lessons.map { lessons in { lesson = lessons.make($0) } })
    }

    private var status: some View {
        Text(verbatim: added ? String(localized: "Added to Games") : model.state)
            .voice(.name)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("status")
    }

    private var ruler: some View {
        GameRuler(count: model.count, place: model.ply, lastMove: model.lastMove) { model.look(at: $0) }
    }

    private var actions: some View {
        let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.s))
        return VStack(spacing: Space.s) {
            pair {
                Button("Set up") { model.beginSetup() }.accessibilityIdentifier("set-up")
                Button("FEN") { sheet = .fen }.accessibilityIdentifier("fen")
            }
            pair {
                Button("Play from here") {
                    let position = model.position
                    close?()
                    app.chooseNewGame(from: position)
                }
                .disabled(model.position.legalMoves().isEmpty)
                .accessibilityIdentifier("play-from-here")
                Button("Add to Games") { sheet = .add }.disabled(model.moves.isEmpty).accessibilityIdentifier("add-to-games")
            }
        }
        .buttonStyle(QuietButton())
    }

    /// The first line, and the others under the move they replace.
    private func moveList(scrolls: Bool) -> some View {
        MoveList(moves: model.notation, place: model.ply, first: model.start.sideToMove, number: model.start.fullmoveNumber,
                 walk: model.walk, scrolls: scrolls) { model.lookInFirstLine(at: $0) }
    }

    #if os(macOS)
    private var content: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > 620
            let layout = wide ? AnyLayout(HStackLayout(spacing: Space.l)) : AnyLayout(VStackLayout(spacing: Space.s))
            layout {
                BoardView(controller: model.board, style: .framed).layoutPriority(1)
                VStack(spacing: Space.s) {
                    header
                    status
                    engineLines.frame(maxWidth: .infinity, alignment: .leading)
                    planButton
                    // A reading is long: it takes the list's room.
                    if reading.state != .closed {
                        ScrollView { planText }.scrollBounceBehavior(.basedOnSize).ruledWhileMore()
                    } else if wide {
                        moveList(scrolls: true).frame(maxHeight: .infinity)
                    }
                    ruler
                    actions
                }
                .frame(width: wide ? 280 : nil)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    #else
    private var content: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.l) {
                    BoardView(controller: model.board).layoutPriority(1)
                    ScrollView {
                        VStack(spacing: Space.s) {
                            status; ruler; engineLines; planButton; planText; actions
                            if !model.moves.isEmpty { moveList(scrolls: false) }
                        }
                    }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(minWidth: 210)
                }
                .padding(.bottom, Space.s)
            } else {
                ScrollView {
                    VStack(spacing: Space.s) {
                        status
                        BoardView(controller: model.board)
                        ruler
                        engineLines
                        planButton
                        planText
                        actions
                        if !model.moves.isEmpty { moveList(scrolls: false) }
                    }
                    .padding(.bottom, Space.s)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    #endif
}

/// Putting the pieces where you want them.
private struct SetupScreen: View {
    let model: AnalysisModel
    let newPhoto: (() -> Void)?
    let close: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var header: some View {
        ScreenHeader(title: model.setup?.isScanned == true ? String(localized: "Check the position") : String(localized: "Set up a position"), close: close)
    }

    var body: some View {
        VStack(spacing: Space.s) {
            #if os(iOS)
            header
            #endif
            if let setup = model.setup {
                GeometryReader { proxy in
                    if proxy.size.width > proxy.size.height {
                        HStack(spacing: Space.l) {
                            board(setup).layoutPriority(1)
                            VStack(spacing: Space.s) {
                                #if os(macOS)
                                header
                                #endif
                                ScrollView { controls(setup) }.scrollBounceBehavior(.basedOnSize).ruledWhileMore()
                            }
                            .frame(minWidth: 280, maxWidth: 420)
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                    } else {
                        ScrollView {
                            VStack(spacing: Space.m) {
                                #if os(macOS)
                                header
                                #endif
                                board(setup)
                                controls(setup)
                            }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .ruledWhileMore()
                    }
                }
            }
        }
    }

    private func board(_ setup: Setup) -> some View {
        SetupBoard(pieces: setup.pieces, flipped: model.board.flipped, marked: setup.doubtful) { model.setup?.press($0) }
            #if os(macOS)
            .padding(Stroke.block)
            .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block).aspectRatio(1, contentMode: .fit) }
            #endif
    }

    private func controls(_ setup: Setup) -> some View {
        VStack(spacing: Space.m) {
            if setup.isScanned { compare(setup) }
            Text("Choose a piece, then press the squares for it")
                .font(.subheadline).foregroundStyle(.soft).multilineTextAlignment(.center)
            VStack(spacing: Space.xs) {
                ForEach(Side.allCases, id: \.self) { side in
                    HStack(spacing: Space.xs) {
                        ForEach(PieceKind.allCases.reversed(), id: \.self) { kind in choice(Piece(side: side, kind: kind), setup) }
                    }
                }
                Button { model.setup?.chosen = nil } label: {
                    Label("Take a piece away", systemImage: "eraser")
                        .frame(maxWidth: .infinity, minHeight: Target.least)
                        .background(setup.chosen == nil ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
                        .foregroundStyle(setup.chosen == nil ? .paper : .ink)
                        .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.hair) }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(setup.chosen == nil ? .isSelected : [])
            }
            Choice(title: "To move", selection: Binding { setup.sideToMove } set: { model.setup?.sideToMove = $0 },
                   options: Side.allCases.map { ($0, StatusWording.name($0)) })
            VStack(alignment: .leading, spacing: Space.s) { castling(setup) }.frame(maxWidth: .infinity, alignment: .leading)
            if let problem = setup.problem {
                Text(verbatim: problem).multilineTextAlignment(.center).accessibilityIdentifier("problem")
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.s))
            layout {
                if setup.isScanned, let newPhoto {
                    Button("New photo", action: newPhoto).accessibilityIdentifier("new-photo")
                    Button("Turn a quarter") { model.setup?.turn() }.accessibilityIdentifier("turn-quarter")
                } else {
                    Button("Clear") { model.setup?.clear() }
                    Button("Usual start") { model.setup = Setup(.start) }
                }
            }
            .buttonStyle(QuietButton())
            Button("Done") { model.finishSetup() }.buttonStyle(MainButton()).accessibilityIdentifier("setup-done")
        }
        .padding(.bottom, Space.s)
    }

    /// The photo, to compare with the board above it.
    private func compare(_ setup: Setup) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            if let photo = setup.photo {
                Image(photo.image, scale: 1, label: Text("Your photo"))
                    .resizable()
                    .frame(width: 132, height: 132)
                    .border(.ink, width: Stroke.block)
            }
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Is everything where it is on your board?")
                if !setup.doubtful.isEmpty { Text("The squares with a frame are worth a second look.") }
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("compare")
    }

    @ViewBuilder private func castling(_ setup: Setup) -> some View {
        let rights: [(Character, LocalizedStringKey)] = [
            ("K", "White may castle kingside"), ("Q", "White may castle queenside"),
            ("k", "Black may castle kingside"), ("q", "Black may castle queenside"),
        ]
        ForEach(rights.filter { setup.canCastle($0.0) }, id: \.0) { letter, title in
            Toggle(title, isOn: Binding { setup.castling.contains(letter) } set: { on in
                if on { model.setup?.castling.insert(letter) } else { model.setup?.castling.remove(letter) }
            })
            .tint(Tone.hot.color(scheme))
            .padding(.trailing, Space.xs)
        }
    }

    private func choice(_ piece: Piece, _ setup: Setup) -> some View {
        Button { model.setup?.chosen = piece } label: {
            PieceImage(piece)
                .frame(maxWidth: .infinity, minHeight: 48, maxHeight: 48)
                // Solid like the square of a piece picked up.
                .background(setup.chosen == piece ? Tone.hot : .wash, ignoresSafeAreaEdges: [])
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: BoardWording.name(piece)))
        .accessibilityAddTraits(setup.chosen == piece ? .isSelected : [])
    }
}

/// The position as FEN, to copy, or to replace with another one.
private struct FENSheet: View {
    let model: AnalysisModel
    @State private var text = ""
    @State private var wrong = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                ScreenHeader(title: String(localized: "Position (FEN)"), close: { dismiss() })
                HStack(spacing: Space.xs) {
                    TextField(text: $text, axis: .vertical) { Text("FEN") }
                        .font(.body.monospaced())
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .accessibilityIdentifier("fen-text")
                    // Emptied first, so that pasting puts in the whole position and nothing else.
                    if !text.isEmpty {
                        Button { text = "" } label: { Image(systemName: "xmark").font(.body.weight(.bold)).frame(width: Target.least, height: Target.least).contentShape(.rect) }
                            .buttonStyle(.plain)
                            .foregroundStyle(.soft)
                            .accessibilityLabel(Text("Clear text"))
                    }
                }
                .padding(Space.m)
                .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block) }
                if wrong { Text("That isn't a position.").accessibilityIdentifier("problem") }
                Button("Copy") { Pasteboard.copy(text) }.buttonStyle(QuietButton())
                Button("Load this position") {
                    if let position = Position(pasted: text) {
                        model.load(position)
                        dismiss()
                    } else {
                        wrong = true
                    }
                }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("load-fen")
            }
            .padding(Space.l)
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
        .onAppear { text = model.position.fen }
        .onChange(of: text) { wrong = false }
        #if os(macOS)
        .frame(width: 520, height: 320)
        #endif
    }
}

/// The names and the result, all optional.
private struct AddSheet: View {
    let app: AppModel
    let model: AnalysisModel
    let added: () -> Void
    @State private var white = ""
    @State private var black = ""
    @State private var result: GameResult?
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                ScreenHeader(title: String(localized: "Add to Games"), close: { dismiss() })
                field("White", $white, id: "white-name")
                field("Black", $black, id: "black-name")
                HStack(spacing: Space.m) {
                    Text("Result").voice(.action)
                    Spacer(minLength: 0)
                    Picker("Result", selection: $result) {
                        Text("No result").tag(GameResult?.none)
                        Text("White won").tag(Optional(GameResult.white))
                        Text("Black won").tag(Optional(GameResult.black))
                        Text("Draw").tag(Optional(GameResult.draw))
                    }
                    .labelsHidden()
                    .tint(Tone.ink.color(scheme))
                }
                .frame(minHeight: Target.bar)
                .overlay(alignment: .bottom) { Rule() }
                if failed { Text("It couldn't be saved.") }
                Button("Add") { add() }.buttonStyle(MainButton()).accessibilityIdentifier("add")
            }
            .padding(Space.l)
        }
        .foregroundStyle(.ink)
        .background(PageBackground())
        #if os(macOS)
        .frame(width: 420, height: 340)
        #endif
    }

    private func field(_ title: LocalizedStringKey, _ text: Binding<String>, id: String) -> some View {
        TextField(text: text, prompt: Text(title).foregroundStyle(.soft)) { Text(title) }
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .padding(.horizontal, Space.m)
            .frame(minHeight: Target.least)
            .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.block) }
            .accessibilityIdentifier(id)
    }

    private func add() {
        guard let database = app.database else { return }
        Task {
            do {
                try await database.add(model.record(white: white, black: black, result: result))
                added()
                dismiss()
            } catch {
                failed = true
            }
        }
    }
}
