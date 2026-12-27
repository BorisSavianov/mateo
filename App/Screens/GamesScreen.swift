import BoardUI
import ChessCore
import Storage
import SwiftUI
import UniformTypeIdentifiers

/// Every finished or imported game, with search. Recently Deleted is at the end. On the Mac the list
/// stands beside the game you chose from it.
struct GamesScreen: View {
    let app: AppModel
    @State private var model: GamesModel
    @State private var transfer = TransferModel()
    @State private var shown: Shown?
    /// Goes up when this screen has changed the games.
    @State private var changes = 0
    @State private var picking = false
    @State private var deleting: LibraryGame?
    @Environment(\.colorScheme) private var scheme

    enum Shown: Identifiable {
        case game(SavedGameModel)
        case deleted
        case board(AnalysisModel, restores: Bool)
        case scan(ScanModel)

        var id: String {
            switch self {
            case .game(let model): model.id
            case .deleted: "deleted"
            case .board: "board"
            case .scan: "scan"
            }
        }
    }

    init(app: AppModel, model: GamesModel = GamesModel()) {
        self.app = app
        _model = State(initialValue: model)
    }

    private struct Reading: Equatable {
        let filter: LibraryFilter
        let changes: Int
        let ready: Bool
    }

    var body: some View {
        layout
            .foregroundStyle(Theme.text(scheme))
            .task(id: Reading(filter: model.filter, changes: changes + transfer.changes + app.reviewsClosed + (app.sync?.arrivals ?? 0), ready: app.database != nil)) {
                if let database = app.database { await model.reload(database) }
            }
            .task(id: app.database != nil) {
                // Opening names are worked out beside the list, and it is read again once they are in.
                guard let database = app.database, let names = app.names else { return }
                try? await database.nameOpenings(names)
                changes += 1
            }
            .onChange(of: app.wantsImport, initial: true) { _, wanted in
                guard wanted else { return }
                app.wantsImport = false
                picking = true
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [PGNDocument.type, .plainText]) { result in
                if case .success(let url) = result, let database = app.database { transfer.importFile(url, into: database, names: app.names) }
            }
            .fileExporter(isPresented: Binding { transfer.file != nil } set: { if !$0 { transfer.fileSaved() } }, item: transfer.file,
                          contentTypes: [PGNDocument.type], defaultFilename: "Mateo games") { _ in transfer.fileSaved() }
            .sheet(isPresented: Binding { transfer.isBusy } set: { if !$0 { transfer.close() } }) {
                TransferScreen(app: app, transfer: transfer)
            }
            .confirmationDialog(Text("Delete this game?"), isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } },
                                titleVisibility: .visible, presenting: deleting) { game in
                Button("Delete", role: .destructive) { delete(game.id) }.accessibilityIdentifier("confirm-delete")
            } message: { Text("It stays in Recently Deleted for 30 days.\n\(LibraryWording.detail($0))") }
            #if MATEO_TEST
            .task { await showForTests() }
            #endif
    }

    #if os(macOS)
    private var layout: some View {
        HStack(alignment: .top, spacing: 24) {
            list.frame(width: 300)
            Group {
                if let shown {
                    screen(shown).id(shown.id)
                } else {
                    Text(model.all == 0 ? "" : "Choose a game to step through it")
                        .foregroundStyle(Theme.secondary(scheme))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24))
    }
    #else
    private var layout: some View {
        list
            .padding(.horizontal, 16)
            .fullScreenCover(item: $shown) { shown in
                screen(shown)
                    .padding(.horizontal, 12)
                    .background(PageBackground())
                    .environment(\.boardHighContrast, app.highContrast)
                    .environment(\.boardHaptics, app.haptics)
            }
    }
    #endif

    @ViewBuilder private func screen(_ shown: Shown) -> some View {
        switch shown {
        case .game(let game):
            SavedGameScreen(app: app, model: game, close: close, analyse: { position, moves in
                let board = AnalysisModel()
                board.load(position, moves: moves)
                self.shown = .board(board, restores: false)
            }, changed: { changes += 1 })
        case .deleted:
            RecentlyDeletedScreen(app: app, close: close) { changes += 1 }
        case .board(let board, let restores):
            AnalysisScreen(app: app, model: board, restores: restores, close: close)
        case .scan(let scan):
            #if os(iOS)
            ScanScreen(app: app, model: scan, close: close)
            #else
            EmptyView()
            #endif
        }
    }

    private func close() {
        shown = nil
        changes += 1
    }

    // MARK: The list

    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            switch app.library {
            case .opening: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let problem):
                ProblemNote(app: app, problem: problem)
                Spacer()
            case .ready:
                if let problem = model.problem {
                    ProblemNote(app: app, problem: problem)
                    Spacer()
                } else if !model.loaded {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if model.all == 0, model.needNewerApp == 0 {
                    ScrollView { NoGames(app: app, hasDeleted: model.deleted > 0, importFile: { picking = true }, showDeleted: { shown = .deleted }) }
                        .scrollBounceBehavior(.basedOnSize)
                } else {
                    #if os(macOS)
                    searching
                    #endif
                    games
                }
            }
        }
    }

    private var header: some View {
        HStack {
            PlaceTitle(title: "Games")
            Spacer()
            MoreMenu(symbol: "plus", name: "Add") {
                Button("Import a PGN file", systemImage: "square.and.arrow.down") { picking = true }
                Button("Set up a position", systemImage: "square.grid.3x3") { shown = .board(AnalysisModel(), restores: true) }
                #if os(iOS)
                Button("Scan a board", systemImage: "camera.viewfinder") { shown = .scan(TestHooks.scan(app.scanStore)) }
                #endif
                if model.all > 0 {
                    Button("Export all games", systemImage: "square.and.arrow.up") {
                        if let database = app.database { transfer.export(nil, from: database) }
                    }
                }
            }
            .disabled(app.database == nil)
        }
    }

    private var searching: some View {
        VStack(alignment: .leading, spacing: 10) {
            SearchField(app: app, words: $model.filter.words)
            Filters(filter: $model.filter, months: model.months, openings: model.openings)
        }
    }

    private var games: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // On the iPhone they scroll with the list, so that large words and a turned phone leave it room.
                #if os(iOS)
                searching.padding(.bottom, 4)
                #endif
                if model.needNewerApp > 0 {
                    Text(model.needNewerApp == 1 ? String(localized: "1 game needs the newer version of this app.")
                         : String(localized: "\(model.needNewerApp) games need the newer version of this app."))
                        .font(.subheadline).foregroundStyle(Theme.secondary(scheme)).padding(.vertical, 8)
                }
                if model.days.isEmpty {
                    VStack(spacing: 12) {
                        Text("No game matches")
                        Button("Show all games") { model.filter = LibraryFilter() }.buttonStyle(QuietButton())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 32)
                }
                ForEach(model.days) { day in
                    Text(verbatim: day.title)
                        .font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                        .padding(.top, 12).padding(.bottom, 2)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(day.games) { game in
                        GameLine(game: game, chosen: shown?.id == game.id, open: { open(game) }) {
                            menu(game)
                        }
                        .onAppear { if let database = app.database { Task { await model.more(database, after: game) } } }
                    }
                }
                if model.deleted > 0 {
                    Divider().padding(.top, 12)
                    PlaceRow(title: "Recently Deleted", symbol: "trash") { shown = .deleted }.accessibilityIdentifier("recently-deleted")
                }
            }
            .padding(.bottom, 16)
            .padding(.horizontal, 8)
        }
        .padding(.horizontal, -8) // the chosen line stands out to both sides
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }

    @ViewBuilder private func menu(_ game: LibraryGame) -> some View {
        if game.kind == .imported || game.kind == .devices {
            Button("I played White") { choose(.white, in: game.id) }
            Button("I played Black") { choose(.black, in: game.id) }
            Button("Neither was me") { choose(nil, in: game.id) }
            Divider()
        }
        Button("Export game", systemImage: "square.and.arrow.up") {
            if let database = app.database { transfer.export([game.id], from: database) }
        }
        Button("Delete", systemImage: "trash", role: .destructive) { deleting = game }
    }

    private func choose(_ side: Side?, in id: String) {
        Task {
            try? await app.database?.setSide(id, side)
            changes += 1
        }
    }

    private func open(_ game: LibraryGame) {
        Task {
            guard let database = app.database, let record = try? await database.game(game.id),
                  let saved = SavedGameModel(record: record, line: game) else { return }
            shown = .game(saved)
        }
    }

    private func delete(_ id: String) {
        Task {
            try? await app.database?.setDeleted(id, true)
            if shown?.id == id { shown = nil }
            changes += 1
        }
    }

    #if MATEO_TEST
    private func showForTests() async {
        guard let place = TestHooks.gamesPlace else { return }
        while !model.loaded { try? await Task.sleep(for: .milliseconds(50)) }
        switch place {
        case "game": if let first = model.days.first?.games.first { open(first) }
        case "reviewed":
            guard let first = model.days.first?.games.first, let record = try? await app.database?.game(first.id) else { return }
            let review = app.review(of: record)
            await review.load()
            while review.state == .running { try? await Task.sleep(for: .milliseconds(100)) }
            await review.finishSaving()
            open(first)
            changes += 1
        case "deleted": shown = .deleted
        #if os(iOS)
        case "scan": shown = .scan(TestHooks.scan(app.scanStore))
        #endif
        case "import": if let database = app.database { transfer.importText(TestHooks.samplePGN, into: database, names: app.names) }
        default: break
        }
    }
    #endif
}

/// The name of one of the app's places, at its top.
struct PlaceTitle: View {
    let title: LocalizedStringKey
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        Text(title).font(.custom(Lettering.face(weight), size: 32, relativeTo: .largeTitle)).accessibilityAddTraits(.isHeader)
    }
}

private struct SearchField: View {
    let app: AppModel
    @Binding var words: String
    @FocusState private var focused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary(scheme)).accessibilityHidden(true)
            // A field keeps to one line, so the long prompt would shrink or be cut with large words.
            TextField(text: $words, prompt: Text(typeSize.isAccessibilitySize ? "Search" : "Player, opening or result")
                .foregroundStyle(Theme.secondary(scheme))) { Text("Search") }
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                #endif
                .focused($focused)
                .accessibilityIdentifier("search")
                .onChange(of: app.wantsSearch, initial: true) { _, wanted in
                    guard wanted else { return }
                    app.wantsSearch = false
                    focused = true
                }
            if !words.isEmpty {
                Button { words = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.secondary(scheme))
                    .accessibilityLabel(Text("Clear search"))
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Theme.pill(scheme), in: .rect(cornerRadius: 22))
    }
}

private struct Filters: View {
    @Binding var filter: LibraryFilter
    let months: [String]
    let openings: [String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Chip(name: filter.result.map(resultName) ?? String(localized: "Result"), chosen: filter.result != nil) {
                Picker("Result", selection: $filter.result) {
                    Text("Any result").tag(LibraryFilter.Result?.none)
                    ForEach(LibraryFilter.Result.allCases, id: \.self) { Text(verbatim: resultName($0)).tag(Optional($0)) }
                }
                .pickerStyle(.inline)
            }
            Chip(name: filter.period.map(LibraryWording.month) ?? String(localized: "Date"), chosen: filter.period != nil) {
                Picker("Date", selection: $filter.period) {
                    Text("Any date").tag(String?.none)
                    ForEach(periods, id: \.self) { Text(verbatim: LibraryWording.month($0)).tag(Optional($0)) }
                }
                .pickerStyle(.inline)
            }
            Chip(name: filter.opening ?? String(localized: "Opening"), chosen: filter.opening != nil) {
                Picker("Opening", selection: $filter.opening) {
                    Text("Any opening").tag(String?.none)
                    ForEach(openings, id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
                }
                .pickerStyle(.inline)
            }
        }
    }

    /// Each year, followed by its months.
    private var periods: [String] {
        var periods: [String] = []
        for month in months {
            let year = String(month.prefix(4))
            if !periods.contains(year) { periods.append(year) }
            if month.count > 4 { periods.append(month) }
        }
        return periods
    }

    private func resultName(_ result: LibraryFilter.Result) -> String {
        switch result {
        case .won: String(localized: "Won")
        case .lost: String(localized: "Lost")
        case .drawn: String(localized: "Drawn")
        }
    }
}

private struct Chip<Content: View>: View {
    let name: String
    let chosen: Bool
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu { content } label: {
            HStack(spacing: 4) {
                Text(verbatim: name).lineLimit(1)
                Image(systemName: "chevron.down").imageScale(.small).accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(chosen ? Theme.chosenText(scheme) : Theme.text(scheme))
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(chosen ? Theme.chosen(scheme) : Theme.pill(scheme), in: .capsule)
            .contentShape(.capsule)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }
}

private struct GameLine<Actions: View>: View {
    let game: LibraryGame
    let chosen: Bool
    let open: () -> Void
    @ViewBuilder var actions: Actions
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: LibraryWording.headline(game)).font(.custom(Lettering.face(weight), size: 19, relativeTo: .body))
                    Text(verbatim: LibraryWording.detail(game)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let graph = game.graph { SmallGraph(graph: graph) }
            }
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(chosen ? Theme.pill(scheme) : .clear, in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .contextMenu { actions }
        .accessibilityValue(game.graph == nil ? Text(verbatim: "") : Text("Reviewed"))
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("game-line")
    }
}

/// What will appear here, and two ways to start.
private struct NoGames: View {
    let app: AppModel
    let hasDeleted: Bool
    let importFile: () -> Void
    let showDeleted: () -> Void
    @State private var picture = BoardController()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(spacing: 14) {
            BoardView(controller: picture, style: .framed, use: .picture)
                .frame(maxWidth: 220)
                .accessibilityHidden(true)
                .padding(.top, 16)
            Text("No games yet").font(.custom(Lettering.face(weight), size: 26, relativeTo: .title2)).accessibilityAddTraits(.isHeader)
            Text("Games you finish are kept here.")
                .foregroundStyle(Theme.secondary(scheme))
                .multilineTextAlignment(.center)
            Button("Play a game") { app.chooseNewGame() }.buttonStyle(MainButton())
            Button("Import a PGN file", action: importFile).buttonStyle(QuietButton()).accessibilityIdentifier("import")
            if hasDeleted { PlaceRow(title: "Recently Deleted", symbol: "trash", open: showDeleted).accessibilityIdentifier("recently-deleted") }
        }
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
    }
}
