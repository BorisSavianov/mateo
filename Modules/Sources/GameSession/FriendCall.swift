import Foundation
import Observation

/// The call a friend is in, as the game sees it. The app joins SharePlay's group session to it, and tests have
/// their own.
@MainActor public protocol FriendRoom: AnyObject {
    /// To this person, or to everyone in the call while it isn't known who the other player is.
    func send(_ data: Data, to person: UUID?)
}

/// One call with a friend: the game's session, carried over the call's messages by `FriendLink`.
@MainActor
@Observable
public final class FriendCall {
    public let session: LinkedSession
    /// Somebody else is in the call, or the other player if that is known.
    public private(set) var isFriendHere = false
    /// The game already has its two players, and you aren't one of them.
    public private(set) var isFull = false
    public private(set) var hasEnded = false

    /// Told after every change of the three above.
    @ObservationIgnored public var onChange: (() -> Void)?

    /// One connection. It is the session's channel until the next one.
    private final class Wire: LinkChannel {
        let number: Int
        weak var call: FriendCall?

        init(_ number: Int, _ call: FriendCall) { (self.number, self.call) = (number, call) }
        func send(_ message: Data) { call?.send(message, on: number) }
        func close() { call?.closed(self) }
    }

    /// After a connection is given up, the next one waits this long.
    private static let pause = Duration.seconds(1)

    @ObservationIgnored private var link: FriendLink
    @ObservationIgnored private let room: any FriendRoom
    @ObservationIgnored private let timer: any GameTimer
    @ObservationIgnored private var wire: Wire?
    @ObservationIgnored private var others: Set<UUID> = []
    @ObservationIgnored private var isAway = false
    @ObservationIgnored private var again: Task<Void, Never>?

    /// `device` names this run in the game's messages and ids. It says nothing about the person.
    public init(isHost: Bool, room: any FriendRoom, store: any LinkStore, timer: any GameTimer = SystemTimer(),
                device: String = String(UUID().uuidString.lowercased().prefix(8)),
                instance: Int = .random(in: 1...Int(Int32.max))) {
        self.room = room
        self.timer = timer
        link = FriendLink(isHost: isHost, instance: instance)
        session = LinkedSession(role: isHost ? .host : .guest, device: device, play: .friend, store: store, timer: timer)
    }

    isolated deinit { again?.cancel() }

    public func received(_ data: Data, from person: UUID) {
        guard !hasEnded, !isAway else { return }
        carryOut(link.receive(data, from: person))
    }

    /// Who else is in the call.
    public func present(_ people: Set<UUID>) {
        guard !hasEnded else { return }
        others = people
        carryOut(link.present(people))
        set(\.isFriendHere, link.other.map { people.contains($0) } ?? !people.isEmpty)
        connectIfNeeded()
    }

    /// The app is no longer in front: the running clock stops, and the connection goes.
    public func away() {
        isAway = true
        drop()
    }

    public func back() {
        guard isAway else { return }
        isAway = false
        connectIfNeeded()
    }

    /// The call is over, or you have left it.
    public func ended() {
        guard !hasEnded else { return }
        set(\.isFriendHere, false)
        drop()
        set(\.hasEnded, true)
    }

    // MARK: Behind it

    private func connectIfNeeded() {
        guard wire == nil, !others.isEmpty, !isAway, !hasEnded, !isFull else { return }
        again?.cancel()
        again = nil
        carryOut(link.connect())
    }

    private func drop() {
        again?.cancel()
        again = nil
        wire = nil
        session.leave()
    }

    private func carryOut(_ effects: [FriendLink.Effect]) {
        for effect in effects {
            switch effect {
            case .opened(let number):
                again?.cancel()
                again = nil
                let next = Wire(number, self)
                wire = next
                session.opened(next)
            case .message(let data):
                if let wire { session.received(data, from: wire) }
            case .send(let data, let person):
                room.send(data, to: person)
            case .full:
                set(\.isFull, true)
                drop()
            case .gone:
                if let old = wire {
                    wire = nil
                    session.closed(old)
                }
            }
        }
    }

    private func send(_ message: Data, on number: Int) { carryOut(link.send(message, on: number)) }

    /// The session has given a connection up, for example after silence. Messages were lost, so a new one is
    /// due while the friend is still here.
    private func closed(_ old: Wire) {
        guard old === wire else { return }
        wire = nil
        again = Task { [timer, weak self] in
            try? await timer.sleep(until: timer.now + Self.pause)
            guard !Task.isCancelled else { return }
            self?.connectIfNeeded()
        }
    }

    private func set(_ path: ReferenceWritableKeyPath<FriendCall, Bool>, _ value: Bool) {
        guard self[keyPath: path] != value else { return }
        self[keyPath: path] = value
        onChange?()
    }
}
