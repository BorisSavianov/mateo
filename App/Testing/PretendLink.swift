#if MATEO_TEST
import ChessCore
import Foundation
import GameSession
import Observation

/// The other device, inside this one, for tests and pictures: the app's own `LinkedSession` with a script.
///
/// -table "accept e7e5 b8c6 lose" takes your invitation, answers with these moves in turn, and then is out of
/// reach. `away` is never there, `pair` needs the code first, `refused` is without the local network,
/// `invite-w-600+0` invites you as White, `decline` says no, `offer` offers a draw and `draw` takes yours.
@MainActor
@Observable
final class PretendCarrier: LinkCarrying {
    private(set) var code: String?
    private(set) var pairingFailed = false
    var hasNoKeys: Bool { false }
    private(set) var isRefused = false

    /// Carries what one side sends to the other, in order.
    private final class Wire: LinkChannel {
        weak var other: Wire?
        weak var session: LinkedSession?
        var isOpen = true
        private var inbox: [Data] = []
        private var work: Task<Void, Never>?

        func send(_ message: Data) { if isOpen { other?.take(message) } }

        private func take(_ message: Data) {
            inbox.append(message)
            guard work == nil else { return }
            work = Task {
                await Task.yield()
                while isOpen, !inbox.isEmpty { session?.received(inbox.removeFirst(), from: self) }
                work = nil
            }
        }

        func close() {
            guard isOpen else { return }
            isOpen = false
            session?.closed(self)
            other?.close()
        }
    }

    private struct Nothing: LinkStore {
        func save(_ record: Data) async throws {}
        func discard(_ id: String) async throws {}
        func remember(_ memory: LinkMemory) async throws {}
    }

    let peer: LinkedSession
    private let session: LinkedSession
    private var script: [String]
    private var wire: Wire?
    private var far: Wire?
    private var isTrusted: Bool
    private var isStarted = false
    private var next: Task<Void, Never>?

    init(session: LinkedSession, script: String, games: [Data] = []) {
        self.session = session
        let words = script.split(separator: " ").map(String.init)
        self.script = words
        isTrusted = !words.contains("pair")
        peer = LinkedSession(role: session.role.other, device: "pretend0", games: games, store: Nothing())
        peer.onChange = { [weak self] in self?.act() }
    }

    func start() {
        isStarted = true
        isRefused = script.first == "refused"
        connect()
    }

    func stop() {
        isStarted = false
        wire?.close()
        wire = nil
    }

    /// Comes back into reach.
    func connect() {
        guard isStarted, isTrusted, wire?.isOpen != true, script.first != "away", !isRefused else { return }
        let mine = Wire(), theirs = Wire()
        (mine.other, theirs.other) = (theirs, mine)
        (mine.session, theirs.session) = (session, peer)
        wire = mine
        far = theirs
        session.opened(mine)
        peer.opened(theirs)
    }

    func lose() { wire?.close() }

    func pair() {
        pairingFailed = false
        code = "402817"
    }

    func confirmCode() {
        code = nil
        isTrusted = true
        connect()
    }

    func denyCode() {
        code = nil
        pairingFailed = true
    }

    /// The next thing in the script, a moment after it becomes possible.
    private func act() {
        guard next == nil else { return }
        next = Task {
            try? await Task.sleep(for: .milliseconds(150))
            next = nil
            step()
        }
    }

    private func step() {
        if peer.invitation != nil {
            script.contains("decline") ? peer.decline() : peer.accept()
            return
        }
        if peer.drawOffered {
            script.contains("draw") ? peer.acceptDraw() : peer.declineDraw()
            return
        }
        guard let word = script.first(where: { !["accept", "decline", "draw", "pair", "away", "refused"].contains($0) }) else { return }
        func used() { if let index = script.firstIndex(of: word) { script.remove(at: index) } }
        if word.hasPrefix("invite-") {
            guard peer.isConnected, !peer.isOpen else { return }
            let parts = word.split(separator: "-").map(String.init)
            used()
            peer.invite(side: parts[1] == "w" ? .white : .black, control: parts.count > 2 ? TimeControl(parts[2]) : nil, start: nil)
        } else if word == "lose" {
            guard peer.isLive, !peer.drawPending, !peer.isYourTurn, peer.state?.game.moves.isEmpty == false else { return }
            used()
            lose()
        } else if word == "drop" { // lost as soon as the game runs, for a picture of it
            guard peer.isLive else { return }
            used()
            lose()
        } else if word == "offer" {
            guard peer.isLive, peer.state?.game.moves.isEmpty == false else { return }
            used()
            peer.offerDraw()
        } else if peer.isYourTurn, let move = Move(uci: word) {
            used()
            try? peer.play(move)
        } else {
            return
        }
        act()
    }
}
#endif
