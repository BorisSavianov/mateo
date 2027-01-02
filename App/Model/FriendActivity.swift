// SharePlay joined to a game over a call (`FriendCall` in `GameSession`). Only the app may use GroupActivities.
import Foundation
import GameSession
import GroupActivities

struct FriendActivity: GroupActivity, Identifiable {
    static let activityIdentifier = (Bundle.main.bundleIdentifier ?? "app.mateo.chess") + ".play"

    /// Names the copy of the app that started it, so that it knows itself after a restart: that one keeps the
    /// official game.
    let starter: String

    var id: String { starter }

    var metadata: GroupActivityMetadata {
        var metadata = GroupActivityMetadata()
        metadata.title = String(localized: "Chess")
        metadata.type = .generic
        return metadata
    }
}

/// A SharePlay session as the game sees it.
@MainActor
final class SharePlayRoom: FriendRoom {
    private let group: GroupSession<FriendActivity>
    private let messenger: GroupSessionMessenger
    private var people: [UUID: Participant] = [:]
    private var tasks: [Task<Void, Never>] = []
    private var sending: Task<Void, Never>?

    init(_ group: GroupSession<FriendActivity>) {
        self.group = group
        messenger = GroupSessionMessenger(session: group)
    }

    /// Joins, and hands on everything the call says. It listens before it joins, so that nothing is missed.
    func join(_ call: FriendCall) {
        let messages = messenger.messages(of: Data.self)
        tasks = [
            Task { [weak call] in
                for await (data, context) in messages { call?.received(data, from: context.source.id) }
            },
            Task { [weak self, weak call, group] in
                for await all in group.$activeParticipants.values {
                    let others = all.filter { $0.id != group.localParticipant.id }
                    self?.people = Dictionary(others.map { ($0.id, $0) }) { $1 }
                    call?.present(Set(others.map(\.id)))
                }
            },
            Task { [weak call, group] in
                for await state in group.$state.values {
                    if case .invalidated = state { call?.ended() }
                }
            },
        ]
        group.join()
    }

    func send(_ data: Data, to person: UUID?) {
        var to = Participants.all
        if let person {
            guard let found = people[person] else { return }
            to = .only(found)
        }
        // One after the other, so that they leave in the order they were written.
        sending = Task { [messenger, previous = sending] in
            await previous?.value
            try? await messenger.send(data, to: to)
        }
    }

    func leave() {
        tasks.forEach { $0.cancel() }
        tasks = []
        group.leave()
    }
}
