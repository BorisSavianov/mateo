import BoardUI
import ChessCore
import SwiftUI

/// A game against the computer: the board, a tray with a clock for each side, and what you can do.
struct GameScreen: View {
    let app: AppModel
    @Bindable var game: GameModel
    let board: Namespace.ID
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @State private var boardHeight: CGFloat?

    private var bottom: Side { game.board.flipped ? .black : .white }

    var body: some View {
        content
            .confirmationDialog(Text("Resign this game?"), isPresented: asking(.resign), titleVisibility: .visible) {
                Button("Resign", role: .destructive) { game.resign() }.accessibilityIdentifier("confirm-resign")
            }
            .confirmationDialog(Text("Start again?"), isPresented: asking(.startAgain), titleVisibility: .visible) {
                Button("Start again", role: .destructive) { app.startAgain() }.accessibilityIdentifier("confirm-start-again")
            } message: {
                Text("This game will be deleted, and a new one begins with the same choices.")
            }
            #if os(iOS)
            .modifier(StayingAwake(game: game))
            #endif
    }

    private func asking(_ question: GameModel.Question) -> Binding<Bool> {
        Binding { game.question == question } set: { if !$0, game.question == question { game.question = nil } }
    }

    private func tray(_ side: Side, boardEdge: VerticalEdge?, slim: Bool = false) -> Tray {
        let shown = game.shown
        return Tray(side: side,
                    status: GameWording.status(for: side, you: game.you, in: shown, lastMove: game.lastMove, lookingBack: game.lookingBack,
                                               hint: game.hint, draw: game.session.drawOffer,
                                               failed: game.session.opponentFailed, problem: game.savingProblem, notice: game.notice),
                    captured: shown.captured(by: side),
                    active: !game.lookingBack && !game.isOver && shown.position.sideToMove == side,
                    boardEdge: boardEdge,
                    name: side == game.you ? String(localized: "You") : GameWording.opponent(game.record),
                    clock: game.clock,
                    slim: slim)
    }

    #if os(macOS)
    private var content: some View {
        VStack(spacing: 14) {
            tray(bottom.opposite, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
            MoveList(game: game).frame(maxHeight: .infinity)
            TypedMove(typed: game.typed, asks: game.isYourTurn && !game.lookingBack)
            tray(bottom, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
            GameActions(app: app, game: game)
        }
    }
    #else
    private var content: some View {
        // The space decides the layout, so it holds on every screen, both ways round and on a fold.
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 16) {
                    boardView
                        .layoutPriority(1)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                    fitted(sideColumn, keepsHeight: false)
                        .frame(minWidth: 210)
                        .frame(height: boardHeight) // level with the board's top and bottom
                }
                .padding(.vertical, 8)
                .padding(.trailing, 8)
                .frame(maxHeight: .infinity)
            } else {
                let small = proxy.size.height < 700
                fitted(portrait(small: small), keepsHeight: true)
            }
        }
    }

    /// Larger words may not fit beside or under the board. Then the screen scrolls, so that the board keeps its size.
    @ViewBuilder private func fitted(_ content: some View, keepsHeight: Bool) -> some View {
        if typeSize.isAccessibilitySize {
            ScrollView { content }
        } else if typeSize > .large {
            ViewThatFits(in: .vertical) {
                content.frame(maxHeight: keepsHeight ? .infinity : nil)
                ScrollView { content }
            }
        } else {
            content.frame(maxHeight: keepsHeight ? .infinity : nil)
        }
    }

    private var boardView: some View {
        BoardView(controller: game.board).matchedGeometryEffect(id: "board", in: board)
    }

    private var sideColumn: some View {
        VStack(spacing: 8) {
            tray(bottom.opposite, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
            Spacer(minLength: 0)
            GameActions(app: app, game: game)
            if !typeSize.isAccessibilitySize { GameRuler(game: game) }
            Spacer(minLength: 0)
            tray(bottom, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
        }
    }

    private func portrait(small: Bool) -> some View {
        VStack(spacing: 0) {
            if !small, !typeSize.isAccessibilitySize {
                Text(verbatim: game.opening ?? " ")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary(scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .accessibilityHidden(game.opening == nil)
                    .accessibilityIdentifier("opening")
            }
            tray(bottom.opposite, boardEdge: .bottom, slim: small)
            boardView.layoutPriority(1)
            tray(bottom, boardEdge: .top, slim: small)
            if !typeSize.isAccessibilitySize {
                GameRuler(game: game).padding(.horizontal, 12).padding(.top, small ? 0 : 10)
            }
            GameActions(app: app, game: game).padding(.top, small ? 0 : 8).padding(.horizontal, 12)
        }
    }
    #endif
}

#if os(iOS)
/// The screen stays on while it's your turn, for five minutes after your last touch (D-040).
private struct StayingAwake: ViewModifier {
    let game: GameModel
    private struct Reason: Equatable {
        let yours: Bool
        let touch: ContinuousClock.Instant
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: game.board.selected) { game.touched() }
            .task(id: Reason(yours: game.isYourTurn, touch: game.lastTouch)) {
                let left = Duration.seconds(300) - (ContinuousClock.now - game.lastTouch)
                UIApplication.shared.isIdleTimerDisabled = game.isYourTurn && left > .zero
                guard game.isYourTurn, left > .zero else { return }
                try? await Task.sleep(for: left)
                if !Task.isCancelled { UIApplication.shared.isIdleTimerDisabled = false }
            }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
#endif

/// What you can do during a game and after it.
struct GameActions: View {
    let app: AppModel
    let game: GameModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        #if os(macOS)
        HStack(spacing: 12) {
            if game.isOver, !game.lookingBack {
                Button("Review") { app.openReview(of: game.savedID) }.accessibilityIdentifier("review")
                Button("Play again") { app.startAgain() }
                Button("New game") { app.chooseNewGame() }
            } else {
                if game.session.opponentFailed {
                    Button("Try again") { game.askAgain() }
                } else if game.lookingBack {
                    Button("Return") { game.returnToGame() }
                } else {
                    Button("Take back") { game.takeBack() }.disabled(!game.session.canTakeBack)
                    Button("Hint") { game.showHint() }.disabled(!game.canHint)
                }
                Menu {
                    Button("Turn board") { game.board.turn() }
                    Divider()
                    Button("Offer a draw") { game.offerDraw() }.disabled(!game.session.canOfferDraw)
                    Button("Start again") { game.question = .startAgain }
                    Button("Finish later") { app.finishLater() }
                    Button("Resign") { game.question = .resign }
                } label: {
                    Text("More")
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
            }
        }
        .buttonStyle(QuietButton())
        #else
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        layout {
            if game.session.opponentFailed {
                action("Try again", "arrow.clockwise", id: "try-again") { game.askAgain() }
            } else if game.lookingBack {
                action("Return", "arrow.uturn.forward", id: "return") { game.returnToGame() }
            } else if game.isOver {
                action("Review", "text.magnifyingglass", id: "review") { app.openReview(of: game.savedID) }
                action("Play again", "arrow.counterclockwise", id: "play-again") { app.startAgain() }
                action("Done", "checkmark", id: "done") { app.finishLater() }
            } else {
                action("Take back", "arrow.uturn.backward", id: "take-back") { game.takeBack() }
                    .disabled(!game.session.canTakeBack)
                action("Hint", "lightbulb", id: "hint") { game.showHint() }
                    .disabled(!game.canHint)
            }
            more
        }
        #endif
    }

    #if os(iOS)
    private func action(_ title: LocalizedStringKey, _ symbol: String, id: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) { ActionLabel(title: title, symbol: symbol) }
            .buttonStyle(ActionStyle())
            .accessibilityIdentifier(id)
    }

    private var more: some View {
        Menu {
            if typeSize.isAccessibilitySize {
                // There is no room for the ruler and the taken pieces beside words this large.
                Section {
                    Button("Previous move", systemImage: "chevron.left") { game.step(-1) }.disabled(game.place == 0)
                    Button("Next move", systemImage: "chevron.right") { game.step(1) }.disabled(!game.lookingBack)
                }
                Section {
                    ForEach([game.you, game.you.opposite], id: \.self) { side in
                        let taken = game.shown.captured(by: side)
                        if !taken.isEmpty {
                            let names = taken.map(BoardWording.name).formatted(.list(type: .and))
                            Text(side == game.you ? "You took: \(names)" : "They took: \(names)")
                        }
                    }
                }
            }
            Button("Turn board", systemImage: "arrow.up.arrow.down") { game.board.turn() }
            if !game.isOver {
                Button("Offer a draw", systemImage: "equal") { game.offerDraw() }.disabled(!game.session.canOfferDraw)
                Button("Start again", systemImage: "arrow.counterclockwise") { game.question = .startAgain }
                Button("Finish later", systemImage: "clock") { app.finishLater() }
                Button("Resign", systemImage: "flag", role: .destructive) { game.question = .resign }
            } else if game.lookingBack {
                Button("Done", systemImage: "checkmark") { app.finishLater() }
            }
        } label: {
            ActionLabel(title: "More", symbol: "ellipsis")
                .foregroundStyle(Theme.text(scheme))
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(.rect)
        }
        .accessibilityIdentifier("more")
    }
    #endif
}

#if os(macOS)
/// Shows the move you are typing. The keys arrive wherever you are on the screen.
struct TypedMove: View {
    let typed: String
    /// Whether a move is wanted now.
    let asks: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if typed.isEmpty {
                Text(asks ? "Type a move, such as Nf3, and press Return" : " ")
            } else {
                Text(verbatim: typed).font(.title3.monospaced()).foregroundStyle(Theme.text(scheme))
            }
        }
        .font(.subheadline)
        .foregroundStyle(Theme.secondary(scheme))
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .accessibilityLabel(Text("Typed move"))
        .accessibilityValue(Text(verbatim: typed))
    }
}

extension View {
    /// The arrows look back and forward. Letters and figures become a move, Return plays it, and Delete and
    /// Escape correct it.
    func typesMoves(_ game: GameModel?) -> some View {
        typesMoves(game?.typing, takes: game?.isOver == false, step: { game?.step($0) }, escape: { game?.board.escape() }, play: { game?.playTyped() })
    }

    /// `takes` says whether a move can be typed now. The arrows work without it.
    func typesMoves(_ typed: TypedText?, takes: Bool, step: @escaping (Int) -> Void,
                    escape: @escaping () -> Void = {}, play: @escaping () -> Void) -> some View {
        onKeyPress(phases: [.down, .repeat]) { press in
            guard let typed else { return .ignored }
            switch press.key {
            case .leftArrow: step(-1); return .handled
            case .rightArrow: step(1); return .handled
            default: break
            }
            guard takes, press.modifiers.isSubset(of: [.shift, .capsLock]) else { return .ignored }
            switch press.key {
            case .return: play()
            case .escape: typed.text = ""; escape()
            case .delete: typed.text = String(typed.text.dropLast())
            default:
                guard let character = press.characters.first, character.isASCII, character.isLetter || character.isNumber || "=-+#".contains(character)
                else { return .ignored }
                if typed.text.count < 8 { typed.text.append(character) }
            }
            return .handled
        }
    }
}
#endif
