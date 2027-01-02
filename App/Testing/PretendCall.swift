#if MATEO_TEST
import ChessCore
import Foundation
import GameSession

/// A call with a friend who is inside this app, for tests and pictures.
///
/// -call "accept e7e5 b8c6 lose" takes your invitation, answers with these moves in turn, and then leaves the
/// call. The words are `PretendCarrier`'s, and `end` ends the call instead.
@MainActor
final class PretendCall {
    /// One person's end of the call. What they say arrives in order, a moment later.
    private final class End: FriendRoom {
        let person = UUID()
        weak var other: End?
        var call: FriendCall?
        private var inbox: [Data] = []
        private var work: Task<Void, Never>?

        func send(_ data: Data, to: UUID?) { other?.take(data) }

        private func take(_ data: Data) {
            inbox.append(data)
            guard work == nil else { return }
            work = Task {
                await Task.yield()
                while !inbox.isEmpty {
                    let next = inbox.removeFirst()
                    if let from = other?.person { call?.received(next, from: from) }
                }
                work = nil
            }
        }
    }

    private struct Nothing: LinkStore {
        func save(_ record: Data) async throws {}
        func discard(_ id: String) async throws {}
        func remember(_ memory: LinkMemory) async throws {}
    }

    /// Yours.
    let call: FriendCall
    private let mine = End(), theirs = End()
    private var player: PretendPlayer?

    init(script: String, store: any LinkStore) {
        (mine.other, theirs.other) = (theirs, mine)
        call = FriendCall(isHost: true, room: mine, store: store)
        mine.call = call
        let friend = FriendCall(isHost: false, room: theirs, store: Nothing())
        theirs.call = friend
        let player = PretendPlayer(script: script, peer: friend.session)
        player.lose = { [weak self] in self?.friendLeaves() }
        player.end = { [weak self] in self?.call.ended() }
        self.player = player
    }

    /// The friend comes into the call, unless they are `away`.
    func join() {
        guard player?.isAway == false else { return }
        call.present([theirs.person])
        theirs.call?.present([mine.person])
    }

    func leave() {
        theirs.call?.ended()
        theirs.call = nil
        player = nil
    }

    private func friendLeaves() {
        theirs.call?.ended()
        call.present([])
    }
}

/// Plays the other side of a pretend connection by a script, a word each time it becomes possible.
@MainActor
final class PretendPlayer {
    private static let settings = ["accept", "decline", "draw", "pair", "away", "refused"]

    var lose: () -> Void = {}
    var end: () -> Void = {}
    let peer: LinkedSession
    private var script: [String]
    private var next: Task<Void, Never>?

    init(script: String, peer: LinkedSession) {
        self.script = script.split(separator: " ").map(String.init)
        self.peer = peer
        peer.onChange = { [weak self] in self?.act() }
    }

    var isAway: Bool { script.contains("away") }
    var refuses: Bool { script.first == "refused" }
    var needsPairing: Bool { script.contains("pair") }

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
        guard let word = script.first(where: { !Self.settings.contains($0) }) else { return }
        func used() { if let index = script.firstIndex(of: word) { script.remove(at: index) } }
        if word.hasPrefix("invite-") {
            guard peer.isConnected, !peer.isOpen else { return }
            let parts = word.split(separator: "-").map(String.init)
            used()
            peer.invite(side: parts[1] == "w" ? .white : .black, control: parts.count > 2 ? TimeControl(parts[2]) : nil, start: nil)
        } else if word == "lose" || word == "end" {
            guard peer.isLive, !peer.drawPending, !peer.isYourTurn, peer.state?.game.moves.isEmpty == false else { return }
            used()
            word == "end" ? end() : lose()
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
