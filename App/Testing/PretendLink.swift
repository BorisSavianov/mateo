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

    private let session: LinkedSession
    private let player: PretendPlayer
    var peer: LinkedSession { player.peer }
    private var wire: Wire?
    private var far: Wire?
    private var isTrusted: Bool
    private var isStarted = false

    init(session: LinkedSession, script: String, games: [Data] = []) {
        self.session = session
        player = PretendPlayer(script: script,
                               peer: LinkedSession(role: session.role.other, device: "pretend0", games: games, store: Nothing()))
        isTrusted = !player.needsPairing
        player.lose = { [weak self] in self?.lose() }
        player.end = { [weak self] in self?.lose() }
    }

    func start() {
        isStarted = true
        isRefused = player.refuses
        connect()
    }

    func stop() {
        isStarted = false
        wire?.close()
        wire = nil
    }

    /// Comes back into reach.
    func connect() {
        guard isStarted, isTrusted, wire?.isOpen != true, !player.isAway, !isRefused else { return }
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
}
#endif
