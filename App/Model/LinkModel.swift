import BoardUI
import ChessCore
import Foundation
import GameSession
import Observation
import Storage

/// Playing someone on your other device, as the screens see it: finding it, inviting, and the board between you.
@MainActor
@Observable
final class LinkModel {
    let session: LinkedSession
    let carrier: any LinkCarrying
    let other: LinkOther
    let board = BoardController()
    let clock = GameClock()
    /// You have chosen this once on this device. Before that it neither looks for the other one nor asks to.
    private(set) var isOn: Bool
    /// The game on the board. A finished one stays there until you're done with it.
    private(set) var table: String?
    /// What the next invitation says. nil for the side is either.
    var side: Side?
    var control: TimeControl? = .preselected
    /// What became of your last invitation, or of the game.
    private(set) var note: String?

    private(set) var shown = Game()
    private(set) var lastMove: String?
    private(set) var moves: [String] = []
    /// How many half-moves the board shows while you look back, or nil for the game as it is.
    private(set) var viewed: Int?
    var asksToResign = false
    var asksToLeave = false
    /// The call with your friend is over.
    private(set) var hasEnded = false

    /// The game goes on, so the app shows it.
    @ObservationIgnored var onLive: (() -> Void)?
    /// It was turned on, for the app to remember.
    @ObservationIgnored var onTurnedOn: (() -> Void)?
    /// The list of unfinished games may have changed.
    @ObservationIgnored var onSaved: (() -> Void)?
    /// The game that travels over the link just now, so that iCloud needn't have every move of it.
    @ObservationIgnored var onHold: ((String?) -> Void)?
    /// The board was put away.
    @ObservationIgnored var onClose: (() -> Void)?
    /// Leaves the call with your friend.
    @ObservationIgnored var leaveCall: (() -> Void)?
    @ObservationIgnored private var wasInviting = false
    @ObservationIgnored private var wasLive = false
    @ObservationIgnored private var wanted: String?
    @ObservationIgnored private var isVisible = true

    init(session: LinkedSession, carrier: any LinkCarrying, isOn: Bool, other: LinkOther = .device) {
        self.other = other
        self.session = session
        self.carrier = carrier
        self.isOn = isOn
        board.movers = []
        board.onPlay = { [weak self] in self?.played($0) }
        session.onChange = { [weak self] in self?.changed() }
        changed()
    }

    // MARK: Finding the other device

    func turnOn() {
        guard !isOn else { return }
        isOn = true
        onTurnedOn?()
        if isVisible { carrier.start() }
    }

    func appeared() {
        isVisible = true
        if isOn { carrier.start() }
    }

    /// The device locks or the app leaves: the clocks stop, and everything is saved.
    func left() async {
        isVisible = false
        guard isOn else { return }
        carrier.stop()
        clock.stop()
        await session.finishWork()
    }

    // MARK: Inviting

    func invite() {
        note = nil
        session.invite(side: side ?? (Bool.random() ? .white : .black), control: control, start: nil)
    }

    /// Asks to go on with an unfinished game, as soon as the other device is there.
    func resume(_ id: String) {
        note = nil
        if session.isOpen, session.gameID == id { return }
        wanted = id
        askForWanted()
    }

    func withdraw() {
        wanted = nil
        wasInviting = false // so that it isn't taken for a refusal
        session.withdraw()
    }

    var isWaiting: Bool { session.isInviting || wanted != nil }

    private func askForWanted() {
        guard let id = wanted, session.isConnected, !session.isInviting, !session.isOpen else { return }
        wanted = nil
        session.resume(id)
    }

    // MARK: The game

    var isFriend: Bool { other == .friend }

    func callEnded() {
        hasEnded = true
        show()
    }

    var isOver: Bool { session.state?.game.outcome != nil }
    var lookingBack: Bool { viewed != nil }
    var place: Int { viewed ?? moves.count }
    /// A game without a move keeps nothing, so there's nothing to resign yet.
    var canResign: Bool { session.isLive && !moves.isEmpty }

    func finishLater() {
        session.finishLater()
        close()
    }

    /// Puts a finished game away.
    func done() {
        guard table != nil, isOver else { return }
        close()
    }

    private func close() {
        table = nil
        viewed = nil
        clock.stop()
        onSaved?()
        onClose?()
    }

    private func played(_ move: Move) {
        do { try session.play(move) } catch { show() }
    }

    private func changed() {
        askForWanted()
        if wasInviting, !session.isInviting, !session.isOpen {
            note = session.isConnected ? other.declined : nil
        }
        wasInviting = session.isInviting
        if session.isOpen, let id = session.gameID, table != id {
            table = id
            viewed = nil
            note = nil
            board.face(session.human ?? .white)
        } else if table != nil, !session.isOpen, !isOver {
            // There is no going on with a friend's game.
            note = isFriend ? String(localized: "The game was left. It is kept without a result.")
                : String(localized: "The game waits. Either of you can go on with it.")
            close()
        }
        clock.follow(session)
        if let viewed, viewed >= session.state?.game.moves.count ?? 0 { self.viewed = nil }
        show()
        onHold?(session.isConnected && session.isOpen && !isOver ? session.gameID : nil)
        let isLive = session.isLive
        if isLive, !wasLive { onLive?() }
        wasLive = isLive
    }

    // MARK: Looking back

    func look(at place: Int) {
        let count = session.state?.game.moves.count ?? 0, place = min(max(place, 0), count)
        viewed = place == count ? nil : place
        show()
    }

    func step(_ count: Int) { look(at: place + count) }

    private func show() {
        guard table != nil, let game = session.state?.game else { return board.movers = [] }
        var position = game.start, words: [String] = []
        for move in game.moves {
            words.append(position.san(for: move))
            position = position.applying(move)
        }
        if words != moves { moves = words }
        if let viewed {
            var past = Game(start: game.start)
            for move in game.moves.prefix(viewed) { try? past.play(move) }
            shown = past
        } else {
            shown = game
        }
        board.movers = viewed == nil && session.isYourTurn ? [session.human ?? .white] : []
        board.follow(shown)
        var before = shown.start
        for move in shown.moves.dropLast() { before = before.applying(move) }
        lastMove = shown.moves.last.map { BoardWording.move($0, in: before) }
    }
}

/// Who is on the other side of the board. Every sentence is a whole one, so that each can be translated.
enum LinkOther {
    case iPhone, mac, friend

    /// Your own other device.
    static var device: LinkOther {
        #if os(macOS)
        .iPhone
        #else
        .mac
        #endif
    }

    /// Their name above their clock.
    var name: String {
        switch self {
        case .iPhone: String(localized: "Your iPhone")
        case .mac: String(localized: "Your Mac")
        case .friend: String(localized: "Your friend")
        }
    }

    /// Only your own devices are looked for.
    var find: LocalizedStringResource {
        switch self {
        case .iPhone: "Find your iPhone"
        case .mac, .friend: "Find your Mac"
        }
    }

    var invite: LocalizedStringResource {
        switch self {
        case .iPhone: "Invite your iPhone"
        case .mac: "Invite your Mac"
        case .friend: "Invite your friend"
        }
    }

    var invited: LocalizedStringResource {
        switch self {
        case .iPhone: "The invitation is on the screen of your iPhone."
        case .mac: "The invitation is on the screen of your Mac."
        case .friend: "Your friend has the invitation."
        }
    }

    var here: LocalizedStringResource {
        switch self {
        case .iPhone: "Your iPhone is nearby"
        case .mac: "Your Mac is nearby"
        case .friend: "Your friend is here"
        }
    }

    var offersDraw: LocalizedStringResource {
        switch self {
        case .iPhone: "Your iPhone offers a draw."
        case .mac: "Your Mac offers a draw."
        case .friend: "Your friend offers a draw."
        }
    }

    var declined: String {
        switch self {
        case .iPhone: String(localized: "Not now, says your iPhone.")
        case .mac: String(localized: "Not now, says your Mac.")
        case .friend: String(localized: "Not now, says your friend.")
        }
    }

    var wantsToGoOn: String {
        switch self {
        case .iPhone: String(localized: "Your iPhone wants to go on with your game.")
        case .mac: String(localized: "Your Mac wants to go on with your game.")
        case .friend: String(localized: "Your friend wants to go on with your game.")
        }
    }

    /// `side` is the inviter's, so you play the other one.
    func invites(_ side: Side?, _ time: String) -> String {
        switch (self, side == .white) {
        case (.iPhone, true): String(localized: "Your iPhone invites you to a game. You play Black. \(time).")
        case (.iPhone, false): String(localized: "Your iPhone invites you to a game. You play White. \(time).")
        case (.mac, true): String(localized: "Your Mac invites you to a game. You play Black. \(time).")
        case (.mac, false): String(localized: "Your Mac invites you to a game. You play White. \(time).")
        case (.friend, true): String(localized: "Your friend invites you to a game. You play Black. \(time).")
        case (.friend, false): String(localized: "Your friend invites you to a game. You play White. \(time).")
        }
    }
}

/// The words of a game between your devices.
enum LinkWording {
    #if os(macOS)
    static var play: LocalizedStringResource { "Play someone on your iPhone" }
    static var lost: LocalizedStringResource { "Your iPhone is locked or out of reach. The game is saved and carries on when it's back." }
    static var looking: LocalizedStringResource { "Looking for your iPhone" }
    static var help: LocalizedStringResource { "Open Mateo on your iPhone, and choose \u{201C}Play someone on your Mac\u{201D} there too." }
    static var refused: LocalizedStringResource {
        "Mateo may not look for your iPhone. Allow it in System Settings, under Privacy & Security, Local Network."
    }
    #else
    static var play: LocalizedStringResource { "Play someone on your Mac" }
    static var lost: LocalizedStringResource { "Your Mac is asleep or out of reach. The game is saved and carries on when it's back." }
    static var looking: LocalizedStringResource { "Looking for your Mac" }
    static var help: LocalizedStringResource { "Open Mateo on your Mac, and choose \u{201C}Play someone on your iPhone\u{201D} there too." }
    static var refused: LocalizedStringResource {
        "Mateo may not look for your Mac. Allow it in Settings, under Privacy & Security, Local Network."
    }
    #endif

    /// What an invitation from the other side says.
    static func invitation(_ invitation: LinkInvitation, from other: LinkOther) -> String {
        if invitation.resumes != nil { return other.wantsToGoOn }
        return other.invites(invitation.side, invitation.control.map { GameWording.time($0) } ?? String(localized: "No clock"))
    }

    @MainActor static func status(for side: Side, in model: LinkModel) -> String {
        let session = model.session, game = model.shown, isYou = side == session.human
        if isYou, session.isUnsaved { return GameWording.saving(.other("")) }
        if game.outcome != nil { return StatusWording.status(for: side, in: game, lastMove: model.lastMove) }
        if model.lookingBack { return side == game.position.sideToMove ? String(localized: "Looking back") : model.lastMove ?? "" }
        if !session.isLive {
            if !isYou {
                if session.isConnected { return String(localized: "One moment") }
                return model.isFriend ? String(localized: "Not here just now") : String(localized: "Looking for it again")
            }
            return session.state?.control == nil ? String(localized: "The game waits") : String(localized: "Clocks paused")
        }
        if !isYou, session.drawPending { return String(localized: "Thinking about the draw") }
        if !isYou, session.drawOffered { return String(localized: "Offers a draw") }
        guard side == game.position.sideToMove else { return model.lastMove ?? "" }
        if !isYou { return String(localized: "Their move") }
        return game.position.isCheck ? String(localized: "You're in check") : String(localized: "Your move")
    }
}

extension GameRecord {
    /// The side of this device's player: yours in a game with the computer, or this device's in one between your two.
    var played: Side? {
        guard kind == .devices else { return you }
        let own = LinkRole.thisDevice == .host ? "mac" : "iphone"
        return json["white"]?["device"]?.string == own ? .white : json["black"]?["device"]?.string == own ? .black : nil
    }
}
