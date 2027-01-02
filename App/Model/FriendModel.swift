import Foundation
import GameSession
import GroupActivities
import Observation
import Storage

/// Playing a friend over SharePlay: starting it, joining it, and the call that goes on.
@MainActor
@Observable
final class FriendModel {
    /// The board of the call you're in, or of the game you were playing when it ended.
    private(set) var link: LinkModel?
    /// What became of the last call.
    private(set) var note: String?
    /// The system's sheet for choosing whom to call is due.
    var asksWhom: FriendActivity?
    private(set) var isStarting = false

    /// A board has been made, for the app to join to the rest of it.
    @ObservationIgnored var onTable: ((LinkModel) -> Void)?
    /// A call was joined, so the app shows it.
    @ObservationIgnored var onCall: (() -> Void)?

    @ObservationIgnored private let database: GameDatabase
    @ObservationIgnored private let eligibility = GroupStateObserver()
    @ObservationIgnored private var call: FriendCall?
    @ObservationIgnored private var leave: (() -> Void)?
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(database: GameDatabase) { self.database = database }

    /// Joins every activity that arrives: one you started, or one a friend did.
    func listen() {
        listening = Task { [weak self] in
            for await group in FriendActivity.sessions() { await self?.join(group) }
        }
    }

    /// In a FaceTime call it starts at once. Without one, the system asks whom to call.
    func start() {
        #if MATEO_TEST
        if let script = TestHooks.callScript {
            let pretend = PretendCall(script: script, store: LinkDatabase(database: database, keepsMemory: false))
            seat(pretend.call) { pretend.leave() }
            pretend.join()
            return
        }
        #endif
        guard !isStarting else { return }
        isStarting = true
        note = nil
        Task {
            defer { isStarting = false }
            let activity = FriendActivity(starter: await starter())
            guard eligibility.isEligibleForGroupSession else { return asksWhom = activity }
            switch await activity.prepareForActivation() {
            case .activationPreferred:
                if (try? await activity.activate()) != true { note = String(localized: "SharePlay didn't start. Try again.") }
            case .activationDisabled: asksWhom = activity
            default: break
            }
        }
    }

    /// Leaves the call you're in and puts its board away.
    func endCall() {
        guard let call, let link else { return }
        self.call = nil // first, so that what follows isn't taken for news
        if link.session.isOpen { link.finishLater() }
        call.ended()
        leave?()
        leave = nil
        self.link = nil
    }

    private func join(_ group: GroupSession<FriendActivity>) async {
        let own = await starter()
        let room = SharePlayRoom(group)
        let call = FriendCall(isHost: group.activity.starter == own, room: room,
                              store: LinkDatabase(database: database, keepsMemory: false))
        seat(call) { room.leave() }
        room.join(call)
        onCall?()
    }

    private func seat(_ call: FriendCall, leave: @escaping () -> Void) {
        endCall()
        let link = LinkModel(session: call.session, carrier: FriendCarrier(call), isOn: true, other: .friend)
        link.leaveCall = { [weak self] in self?.endCall() }
        link.onClose = { [weak self] in
            if self?.call?.hasEnded == true { self?.endCall() }
        }
        call.onChange = { [weak self] in self?.changed() }
        (self.call, self.leave, note, asksWhom) = (call, leave, nil, nil)
        onTable?(link)
        self.link = link
    }

    private func changed() {
        guard let call, let link else { return }
        if call.isFull {
            endCall()
            note = String(localized: "This game already has two players.")
        } else if call.hasEnded {
            link.callEnded()
            // A game on the board stays there until you're done with it.
            if link.table == nil {
                endCall()
                note = String(localized: "The call has ended.")
            }
        }
    }

    /// This copy's own name in the activities it starts.
    private func starter() async -> String {
        if let kept = (try? await database.local("friend-starter"))?.string { return kept }
        let new = UUID().uuidString
        try? await database.setLocal("friend-starter", .string(new))
        return new
    }
}

/// The call in the place of the connection between your devices: nothing to find or to pair.
@MainActor
final class FriendCarrier: LinkCarrying {
    private let call: FriendCall

    init(_ call: FriendCall) { self.call = call }

    var code: String? { nil }
    var pairingFailed: Bool { false }
    var hasNoKeys: Bool { false }
    var isRefused: Bool { false }
    func start() { call.back() }
    func stop() { call.away() }
    func pair() {}
    func confirmCode() {}
    func denyCode() {}
}
