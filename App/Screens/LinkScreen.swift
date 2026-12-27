import BoardUI
import ChessCore
import GameSession
import Storage
import SwiftUI

/// Playing someone on your other device: the board while a game is open, and otherwise the way to one.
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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: LinkWording.play)) { app.closeLink() }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Theme.text(scheme))
        .frame(maxWidth: 560)
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var content: some View {
        if let note = link.note { Text(verbatim: note).accessibilityIdentifier("link-note") }
        if !link.isOn {
            Text("The board is on both devices, and each of you moves on your own. They find each other over the local network, so nothing goes over the internet.")
            Text("Your device will ask whether Mateo may find devices on your network.").foregroundStyle(Theme.secondary(scheme))
            Button { link.turnOn() } label: { Text("Find \(LinkWording.other)") }.buttonStyle(MainButton()).accessibilityIdentifier("link-on")
        } else if let old = link.session.updateNeeded {
            title(old.updateText)
            Text("The two versions can't play with each other.")
        } else if let code = link.carrier.code {
            pairing(code)
        } else if link.carrier.hasNoKeys {
            title(String(localized: "This isn't possible here"))
            Text("This copy of Mateo has no place to keep the key that connects your devices.")
        } else if link.carrier.isRefused {
            title(String(localized: "Not allowed yet"))
            Text(LinkWording.refused).accessibilityIdentifier("link-refused")
        } else if !link.session.isConnected {
            looking
        } else if let invitation = link.session.invitation {
            InvitationCard(link: link, invitation: invitation)
        } else if link.session.isInviting {
            title(String(localized: "Waiting for an answer"))
            Text("The invitation is on the screen of \(LinkWording.other).")
            Button("Take it back") { link.withdraw() }.buttonStyle(QuietButton()).accessibilityIdentifier("withdraw")
        } else {
            inviting
        }
    }

    private func title(_ text: String) -> some View {
        Text(verbatim: text).font(.custom(Lettering.face(weight), size: 24, relativeTo: .title2))
            .accessibilityAddTraits(.isHeader).accessibilityIdentifier("link-title")
    }

    @ViewBuilder private var looking: some View {
        HStack(spacing: 12) {
            title(String(localized: LinkWording.looking))
            ProgressView().controlSize(.small).accessibilityHidden(true)
        }
        Text(LinkWording.help)
        if link.carrier.pairingFailed {
            Text("The devices weren't paired. Try again on both.").accessibilityIdentifier("pairing-failed")
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("They know each other through iCloud Keychain. If that doesn't work, pair them with a code.").foregroundStyle(Theme.secondary(scheme))
            Button("Pair with a code") { link.carrier.pair() }.buttonStyle(QuietButton()).accessibilityIdentifier("pair")
            Text("Press it on both devices. You have two minutes.").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
        }
    }

    @ViewBuilder private func pairing(_ code: String) -> some View {
        title(String(localized: "Do both devices show this code?"))
        Text(verbatim: "\(code.prefix(3)) \(code.suffix(3))")
            .font(.custom(Lettering.face(weight), size: 56, relativeTo: .largeTitle).monospacedDigit())
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: code.map(String.init).joined(separator: " ")))
            .accessibilityIdentifier("pairing-code")
        Button("They match") { link.carrier.confirmCode() }.buttonStyle(MainButton()).accessibilityIdentifier("code-matches")
        Button("They're different") { link.carrier.denyCode() }.buttonStyle(QuietButton()).accessibilityIdentifier("code-differs")
    }

    @ViewBuilder private var inviting: some View {
        Label { Text("\(LinkWording.otherTitle) is nearby") } icon: { Image(systemName: "checkmark.circle").foregroundStyle(Theme.accent(scheme)) }
            .accessibilityIdentifier("nearby")
        Choice(title: "You play", selection: $link.side,
               options: [(.white, StatusWording.name(.white)), (.black, StatusWording.name(.black)), (nil, String(localized: "Either"))])
        TimeChoice(clock: $link.control) {}
        Button { link.invite() } label: { Text("Invite \(LinkWording.other)") }.buttonStyle(MainButton()).accessibilityIdentifier("invite")
    }
}

/// An invitation from the other device, on its Play page or here.
struct InvitationCard: View {
    let link: LinkModel
    let invitation: LinkInvitation
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: LinkWording.invitation(invitation)).foregroundStyle(Theme.text(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("invitation")
            Button("Accept") { link.session.accept() }.buttonStyle(MainButton()).accessibilityIdentifier("accept")
            Button("Not now") { link.session.decline() }.buttonStyle(QuietButton()).accessibilityIdentifier("decline")
        }
        .padding(16)
        .background(Theme.pill(scheme).opacity(0.5), in: .rect(cornerRadius: 16))
        .padding(.vertical, 8)
    }
}

/// The board between you, with a tray and a clock for each.
private struct LinkTable: View {
    let app: AppModel
    @Bindable var link: LinkModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var boardHeight: CGFloat?
    /// What has been typed of a move (Mac).
    @State private var typed = TypedText()

    private var bottom: Side { link.board.flipped ? .black : .white }
    private var waits: Bool { !link.session.isLive && !link.isOver }

    var body: some View {
        content
            .confirmationDialog(Text("Resign this game?"), isPresented: $link.asksToResign, titleVisibility: .visible) {
                Button("Resign", role: .destructive) { link.session.resign() }.accessibilityIdentifier("confirm-resign")
            }
    }

    private func tray(_ side: Side, boardEdge: VerticalEdge? = nil, slim: Bool = false) -> Tray {
        Tray(side: side, status: LinkWording.status(for: side, in: link), captured: link.shown.captured(by: side),
             active: link.session.isLive && !link.lookingBack && link.shown.position.sideToMove == side, boardEdge: boardEdge,
             name: side == link.session.human ? String(localized: "You") : LinkWording.otherTitle, clock: link.clock, slim: slim)
    }

    /// Dimmed while the clocks stand still, so that it's clear why nothing can be moved.
    private var board: some View {
        BoardView(controller: link.board, style: Self.style, use: Self.use)
            .overlay { if waits { Color.black.opacity(0.35).allowsHitTesting(false).accessibilityHidden(true) } }
            .animation(.easeInOut(duration: 0.3), value: waits)
    }

    #if os(macOS)
    private static let style = BoardView.Style.framed, use = BoardView.Use.withoutKeys

    private var content: some View {
        HStack(spacing: 32) {
            board.layoutPriority(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
            VStack(spacing: 14) {
                tray(bottom.opposite).clipShape(.rect(cornerRadius: 14))
                MoveList(moves: link.moves, place: link.place) { link.look(at: $0) }.frame(maxHeight: .infinity)
                TypedMove(typed: typed.text, asks: !link.board.movers.isEmpty)
                tray(bottom).clipShape(.rect(cornerRadius: 14))
                actions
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
                HStack(spacing: 16) {
                    board.layoutPriority(1).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                    ScrollView {
                        VStack(spacing: 8) {
                            tray(bottom.opposite).clipShape(.rect(cornerRadius: 14))
                            tray(bottom).clipShape(.rect(cornerRadius: 14))
                            actions
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(minWidth: 210)
                    .frame(height: boardHeight)
                }
                .padding(.vertical, 8)
                .padding(.trailing, 8)
                .frame(maxHeight: .infinity)
            } else {
                let small = proxy.size.height < 700
                ScrollView {
                    VStack(spacing: 0) {
                        tray(bottom.opposite, boardEdge: .bottom, slim: small)
                        board.frame(width: proxy.size.width, height: proxy.size.width)
                        tray(bottom, boardEdge: .top, slim: small)
                        if !typeSize.isAccessibilitySize {
                            GameRuler(count: link.moves.count, place: link.place, lastMove: link.lastMove) { link.look(at: $0) }
                                .padding(.horizontal, 12).padding(.top, small ? 0 : 10)
                        }
                        actions.padding(.top, 8).padding(.horizontal, 16)
                    }
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    #endif

    @ViewBuilder private var actions: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 10) {
            if link.isOver {
                layout {
                    Button("Review") { if let id = link.table { app.openReview(of: id) } }.accessibilityIdentifier("review")
                    Button("Done") { link.done() }.accessibilityIdentifier("done")
                }
            } else if !link.session.isConnected {
                Text(LinkWording.lost).foregroundStyle(Theme.text(scheme)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("link-lost")
                Button("Finish later") { link.finishLater() }.accessibilityIdentifier("finish-later")
            } else if link.session.drawOffered {
                Text("\(LinkWording.otherTitle) offers a draw.").foregroundStyle(Theme.text(scheme)).accessibilityIdentifier("draw-offer")
                layout {
                    Button("Accept the draw") { link.session.acceptDraw() }.accessibilityIdentifier("accept-draw")
                    Button("Play on") { link.session.declineDraw() }.accessibilityIdentifier("decline-draw")
                }
            } else {
                layout {
                    Button("Offer draw") { link.session.offerDraw() }
                        .disabled(!link.session.isLive || link.session.drawPending || link.moves.isEmpty)
                        .accessibilityIdentifier("offer-draw")
                    Button("Resign") { link.asksToResign = true }.disabled(!link.canResign).accessibilityIdentifier("resign")
                    Button("Finish later") { link.finishLater() }.accessibilityIdentifier("finish-later")
                }
            }
        }
        .buttonStyle(QuietButton())
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 8)
    }
}

/// The screen stays on, or the Mac awake, while a game goes on between your devices.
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
            let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "A game with your iPhone")
            try? await Task.sleep(for: .seconds(86_400)) // until the game stops, which cancels this
            ProcessInfo.processInfo.endActivity(activity)
        }
        #endif
    }
}
