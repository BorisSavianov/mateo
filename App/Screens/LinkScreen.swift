import BoardUI
import ChessCore
import GameSession
import Storage
import SwiftUI

/// Playing someone on your other device or a friend over a call: the board while a game is open, and otherwise the way to one.
struct LinkScreen: View {
    let app: AppModel
    @Bindable var link: LinkModel

    var body: some View {
        Group {
            if link.table != nil { LinkTable(app: app, link: link) } else { LinkLobby(app: app, link: link) }
        }
        .modifier(AwakeWhile(isLive: link.session.isLive))
    }
}

/// Finding the other device, pairing, inviting, and answering an invitation.
private struct LinkLobby: View {
    let app: AppModel
    @Bindable var link: LinkModel
    #if os(macOS)
    /// The pieces set up, as they will be.
    @State private var board = BoardController()
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize

    #if os(macOS)
    var body: some View {
        HStack(spacing: Space.xxl) {
            BoardView(controller: board, style: .framed, use: .picture).layoutPriority(1).accessibilityHidden(true)
            column.frame(minWidth: 336, maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    #else
    var body: some View {
        column
            .frame(maxWidth: 560)
            .padding(.horizontal, Space.l)
    }
    #endif

    private var column: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: link.isFriend ? String(localized: "Play a friend") : String(localized: LinkWording.play)) { app.closeLink() }
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Space.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ruledWhileMore()
            // With the largest words it is held at the bottom, in view before anything is chosen.
            if typeSize.isAccessibilitySize, canInvite { inviteButton.padding(.vertical, Space.xs) }
        }
        .foregroundStyle(.ink)
    }

    /// Whether the choices for an invitation are what the screen shows.
    private var canInvite: Bool {
        link.isOn && !link.hasEnded && link.session.updateNeeded == nil && link.carrier.code == nil && !link.carrier.hasNoKeys
            && !link.carrier.isRefused && link.session.isConnected && link.session.invitation == nil && !link.session.isInviting
    }

    private var inviteButton: some View {
        Button { link.invite() } label: { Text(link.other.invite).lineLimit(1).minimumScaleFactor(0.5) }
            .buttonStyle(MainButton())
            .accessibilityIdentifier("invite")
    }

    @ViewBuilder private var content: some View {
        if let note = link.note { Text(verbatim: note).accessibilityIdentifier("link-note") }
        if !link.isOn {
            Text("The board is on both devices, and each of you moves on your own. They find each other over the local network, so nothing goes over the internet.")
            Text("Your device will ask whether Mateo may find devices on your network.").foregroundStyle(.soft)
            Button { link.turnOn() } label: { Text(link.other.find) }.buttonStyle(MainButton()).accessibilityIdentifier("link-on")
        } else if let old = link.session.updateNeeded {
            title(link.isFriend ? old.updateText(ofFriendFor: link.session.role) : old.updateText)
            Text("The two versions can't play with each other.")
        } else if let code = link.carrier.code {
            pairing(code)
        } else if link.carrier.hasNoKeys {
            title(String(localized: "This isn't possible here"))
            Text("This copy of Mateo has no place to keep the key that connects your devices.")
        } else if link.carrier.isRefused {
            Stamp(mark: "?!", voice: .headline)
            title(String(localized: "Not allowed yet"))
            Text(LinkWording.refused).accessibilityIdentifier("link-refused")
        } else if !link.session.isConnected {
            if link.isFriend { waiting } else { looking }
        } else if let invitation = link.session.invitation {
            InvitationCard(link: link, invitation: invitation)
        } else if link.session.isInviting {
            title(String(localized: "Waiting for an answer"))
            Text(link.other.invited)
            Button("Take it back") { link.withdraw() }.buttonStyle(QuietButton()).accessibilityIdentifier("withdraw")
        } else {
            inviting
        }
        if link.isFriend {
            Button("Stop SharePlay") { link.leaveCall?() }.buttonStyle(QuietButton()).accessibilityIdentifier("stop-shareplay")
        }
    }

    @ViewBuilder private var waiting: some View {
        HStack(spacing: Space.m) {
            title(String(localized: "Waiting for your friend"))
            ProgressView().controlSize(.small).accessibilityHidden(true)
        }
        Text("They join from the notification on their screen, with Mateo on their device.")
    }

    private func title(_ text: String) -> some View {
        Text(verbatim: text).voice(.name)
            .accessibilityAddTraits(.isHeader).accessibilityIdentifier("link-title")
    }

    @ViewBuilder private var looking: some View {
        HStack(spacing: Space.m) {
            title(String(localized: LinkWording.looking))
            ProgressView().controlSize(.small).accessibilityHidden(true)
        }
        Text(LinkWording.help)
        if link.carrier.pairingFailed {
            Text("The devices weren't paired. Try again on both.").accessibilityIdentifier("pairing-failed")
        }
        VStack(alignment: .leading, spacing: Space.s) {
            Text("They know each other through iCloud Keychain. If that doesn't work, pair them with a code.").foregroundStyle(.soft)
            Button("Pair with a code") { link.carrier.pair() }.buttonStyle(QuietButton()).accessibilityIdentifier("pair")
            Text("Press it on both devices. You have two minutes.").font(.subheadline).foregroundStyle(.soft)
        }
    }

    @ViewBuilder private func pairing(_ code: String) -> some View {
        title(String(localized: "Do both devices show this code?"))
        Text(verbatim: "\(code.prefix(3)) \(code.suffix(3))")
            .voice(.shout)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .foregroundStyle(.hot)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: code.map(String.init).joined(separator: " ")))
            .accessibilityIdentifier("pairing-code")
        Button("They match") { link.carrier.confirmCode() }.buttonStyle(MainButton()).accessibilityIdentifier("code-matches")
        Button("They're different") { link.carrier.denyCode() }.buttonStyle(QuietButton()).accessibilityIdentifier("code-differs")
    }

    @ViewBuilder private var inviting: some View {
        Label { Text(link.other.here) } icon: { Image(systemName: "checkmark").foregroundStyle(.hot) }
            .voice(.name)
            .accessibilityIdentifier("nearby")
        Choice(title: "You play", selection: $link.side,
               options: [(.white, StatusWording.name(.white)), (.black, StatusWording.name(.black)), (nil, String(localized: "Either"))])
        TimeChoice(clock: $link.control) {}
        if !typeSize.isAccessibilitySize { inviteButton }
    }
}

/// An invitation from the other device, on its Play page or here.
struct InvitationCard: View {
    let link: LinkModel
    let invitation: LinkInvitation

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(verbatim: LinkWording.invitation(invitation, from: link.other)).voice(.action).foregroundStyle(.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("invitation")
            Button("Accept") { link.session.accept() }.buttonStyle(MainButton()).accessibilityIdentifier("accept")
            Button("Not now") { link.session.decline() }.buttonStyle(QuietButton()).accessibilityIdentifier("decline")
        }
        .padding(Space.l)
        .overlay { Rectangle().strokeBorder(.hot, lineWidth: Stroke.block) }
        .padding(.vertical, Space.s)
    }
}

/// The board between you, with a tray and a clock for each.
private struct LinkTable: View {
    let app: AppModel
    @Bindable var link: LinkModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var boardHeight: CGFloat?
    /// What has been typed of a move (Mac).
    @State private var typed = TypedText()

    private var bottom: Side { link.board.flipped ? .black : .white }
    private var waits: Bool { !link.session.isLive && !link.isOver }
    private var lost: LocalizedStringResource {
        guard link.isFriend else { return LinkWording.lost }
        return link.hasEnded ? "The call has ended. The game is kept without a result."
            : "Your friend has left, or Mateo isn't in front there. The game carries on if they come back."
    }

    var body: some View {
        content
            .confirmationDialog(Text("Resign this game?"), isPresented: $link.asksToResign, titleVisibility: .visible) {
                Button("Resign", role: .destructive) { link.session.resign() }.accessibilityIdentifier("confirm-resign")
            }
            .confirmationDialog(Text("Leave this game? It is kept without a result."), isPresented: $link.asksToLeave,
                                titleVisibility: .visible) {
                Button("Leave the game", role: .destructive) { link.finishLater() }.accessibilityIdentifier("confirm-leave")
            }
    }

    private func tray(_ side: Side, boardEdge: VerticalEdge? = nil, slim: Bool = false, large: Bool = false) -> Tray {
        Tray(side: side, status: LinkWording.status(for: side, in: link), captured: link.shown.captured(by: side),
             active: link.session.isLive && !link.lookingBack && link.shown.position.sideToMove == side, boardEdge: boardEdge,
             name: side == link.session.human ? String(localized: "You") : link.other.name, clock: link.clock, slim: slim, large: large,
             stamp: link.session.human.flatMap { ChessMark.band(side, you: $0, in: link.shown) })
    }

    /// Dimmed while the clocks stand still, so that it's clear why nothing can be moved.
    private var board: some View {
        BoardView(controller: link.board, style: Self.style, use: Self.use)
            .overlay { if waits { Rectangle().fill(.paper.opacity(0.6)).allowsHitTesting(false).accessibilityHidden(true) } }
            .animation(.easeInOut(duration: Motion.fade), value: waits)
    }

    #if os(macOS)
    private static let style = BoardView.Style.framed, use = BoardView.Use.withoutKeys

    private var content: some View {
        HStack(spacing: Space.xxl) {
            board.layoutPriority(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
            VStack(spacing: Space.m) {
                tray(bottom.opposite, boardEdge: .bottom)
                MoveList(moves: link.moves, place: link.place) { link.look(at: $0) }.frame(maxHeight: .infinity).padding(.horizontal, Space.margin)
                TypedMove(typed: typed.text, asks: !link.board.movers.isEmpty)
                tray(bottom, boardEdge: .top, large: true).fixedSize(horizontal: false, vertical: true)
                actions.padding(.horizontal, Space.margin)
            }
            .frame(minWidth: 336, maxWidth: 420)
            .frame(height: boardHeight)
        }
        .focusable()
        .focusEffectDisabled()
        .typesMoves(typed, takes: !link.isOver, step: link.step, escape: { link.board.escape() }) {
            if GameModel.play(typed: typed.text, on: link.board) { typed.text = "" }
        }
    }
    #else
    private static let style = BoardView.Style.plain, use = BoardView.Use.full

    private var content: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.l) {
                    board.layoutPriority(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                    ScrollView {
                        VStack(spacing: Space.s) {
                            tray(bottom.opposite, boardEdge: .bottom)
                            tray(bottom, boardEdge: .top, large: !typeSize.isAccessibilitySize)
                            actions
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(minWidth: 210)
                    .frame(height: boardHeight)
                }
                .padding(.vertical, Space.s)
                .padding(.trailing, Space.s)
                .frame(maxHeight: .infinity)
            } else {
                // As in a game: only larger words make it scroll. Otherwise your clock shrinks to what is left.
                if typeSize > .large {
                    ScrollView { portrait(proxy).frame(minHeight: proxy.size.height) }.scrollBounceBehavior(.basedOnSize)
                } else {
                    portrait(proxy).frame(maxHeight: .infinity)
                }
            }
        }
    }

    private func portrait(_ proxy: GeometryProxy) -> some View {
        let small = proxy.size.height < 700
        return VStack(spacing: 0) {
            tray(bottom.opposite, boardEdge: .bottom, slim: small)
            board.frame(width: proxy.size.width, height: proxy.size.width)
            tray(bottom, boardEdge: .top, slim: small, large: true)
            if !typeSize.isAccessibilitySize {
                GameRuler(count: link.moves.count, place: link.place, lastMove: link.lastMove) { link.look(at: $0) }
                    .padding(.horizontal, Space.m).padding(.top, small ? 0 : 10)
            }
            Spacer(minLength: 0)
            actions.padding(.top, Space.s)
        }
    }
    #endif

    private var actions: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if link.isOver {
                row {
                    cell("Review", id: "review", main: true) { if let id = link.table { app.openReview(of: id) } }
                    cell("Done", id: "done") { link.done() }
                }
            } else if link.hasEnded || !link.session.isConnected {
                said(lost, id: "link-lost")
                row {
                    if link.isFriend {
                        cell("Leave the game", id: "leave-game") { link.finishLater() }
                    } else {
                        cell("Finish later", id: "finish-later") { link.finishLater() }
                    }
                }
            } else if link.session.drawOffered {
                said(link.other.offersDraw, id: "draw-offer")
                row {
                    cell("Accept the draw", id: "accept-draw") { link.session.acceptDraw() }
                    cell("Play on", id: "decline-draw") { link.session.declineDraw() }
                }
            } else {
                row {
                    cell("Offer draw", id: "offer-draw") { link.session.offerDraw() }
                        .disabled(!link.session.isLive || link.session.drawPending || link.moves.isEmpty)
                    cell("Resign", id: "resign") { link.asksToResign = true }.disabled(!link.canResign)
                    if link.isFriend {
                        cell("Leave", id: "leave-game") { link.asksToLeave = true }
                    } else {
                        cell("Finish later", id: "finish-later") { link.finishLater() }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func said(_ words: LocalizedStringResource, id: String) -> some View {
        Text(words).foregroundStyle(.ink).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Space.margin)
            .accessibilityIdentifier(id)
    }

    /// The same row as under a game against the computer: ruled cells on the iPhone, buttons on the Mac.
    private func row(@ViewBuilder _ cells: () -> some View) -> some View {
        #if os(macOS)
        HStack(spacing: Space.s) { cells() }.lineLimit(1).minimumScaleFactor(0.7)
        #else
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout { cells() }.overlay(alignment: .top) { Rule(thickness: Stroke.block) }
        #endif
    }

    @ViewBuilder private func cell(_ title: LocalizedStringKey, id: String, main: Bool = false, perform: @escaping () -> Void) -> some View {
        let button = Button(title, action: perform).accessibilityIdentifier(id)
        #if os(macOS)
        if main { button.buttonStyle(MainButton()) } else { button.buttonStyle(QuietButton()) }
        #else
        button.buttonStyle(CellStyle(main: main))
        #endif
    }
}

/// The screen stays on, or the Mac awake, while a game goes on with another device.
private struct AwakeWhile: ViewModifier {
    let isLive: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .onChange(of: isLive, initial: true) { UIApplication.shared.isIdleTimerDisabled = isLive }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #else
        content.task(id: isLive) {
            guard isLive else { return }
            let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "A game in play")
            try? await Task.sleep(for: .seconds(86_400)) // until the game stops, which cancels this
            ProcessInfo.processInfo.endActivity(activity)
        }
        #endif
    }
}
