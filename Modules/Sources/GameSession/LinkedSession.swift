import ChessCore
import Foundation
import Observation

/// The connection to the other device, as the game sees it. `DeviceLink` provides it and the app joins the two,
/// because a module uses only ChessCore.
@MainActor public protocol LinkChannel: AnyObject {
    func send(_ message: Data)
    func close()
}

/// Where the games between your devices and the link's memory are kept.
public protocol LinkStore: Sendable {
    /// Saves a game as its record says. It may replace moves this device had that the host never got.
    func save(_ record: Data) async throws
    /// The game has no move after all.
    func discard(_ id: String) async throws
    func remember(_ memory: LinkMemory) async throws
}

/// Runs this device's side of a game between your devices: the same shape as `GameSession` where the game
/// screen needs it, and `LinkMachine` behind it.
@MainActor
@Observable
public final class LinkedSession {
    public let role: LinkRole
    /// The game open between the two, or else the latest one. It stands still: `clocks` runs.
    public private(set) var state: GameState?
    public private(set) var gameID: String?
    /// The side of this device's player.
    public private(set) var human: Side?
    /// A game is open between the two, also while the other device is out of reach.
    public private(set) var isOpen = false
    /// Both have the same game, or the host's version of it: the board may open.
    public private(set) var isConnected = false
    /// The board is open and the game goes on.
    public private(set) var isLive = false
    public private(set) var isYourTurn = false
    public private(set) var isClockRunning = false
    /// The other device's invitation, if one stands.
    public private(set) var invitation: LinkInvitation?
    public private(set) var isInviting = false
    public private(set) var drawOffered = false
    public private(set) var drawPending = false
    /// Whose app is too old to play with the other.
    public private(set) var updateNeeded: LinkRole?
    /// The last change couldn't be saved, for example because the device is full. The game goes on.
    public private(set) var isUnsaved = false

    /// Told after every change of the above.
    @ObservationIgnored public var onChange: (() -> Void)?

    @ObservationIgnored private var machine: LinkMachine
    @ObservationIgnored private let store: any LinkStore
    @ObservationIgnored private let timer: any GameTimer
    @ObservationIgnored private var channel: (any LinkChannel)?
    @ObservationIgnored private var shown: LinkGame?
    @ObservationIgnored private var alarm: Task<Void, Never>?
    @ObservationIgnored private var alarmAt: Duration?
    @ObservationIgnored private var work: Task<Void, Never>?

    /// `games` are the records of every game between your devices that this one has.
    public init(role: LinkRole, device: String, play: LinkGame.Play = .devices, memory: LinkMemory = LinkMemory(),
                games: [Data] = [], store: any LinkStore,
                timer: any GameTimer = SystemTimer(), version: LinkVersion = .current,
                begun: @escaping @Sendable () -> String = { Date.now.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: .current)) }) {
        self.role = role
        self.store = store
        self.timer = timer
        machine = LinkMachine(role: role, device: device, play: play, memory: memory, games: games.compactMap { LinkGame(record: $0) },
                              version: version, begun: begun)
        publish()
    }

    isolated deinit { alarm?.cancel() }

    /// Both clocks right now, or nil without a clock.
    public var clocks: Clocks? {
        _ = state
        return machine.clocks(at: timer.now)
    }

    /// A game that reached this device another way, such as through iCloud.
    public func know(_ record: Data) {
        if let game = LinkGame(record: record) { machine.know(game) }
    }

    // MARK: The connection

    /// A connection to the other device, whose key is trusted, has been made.
    public func opened(_ new: any LinkChannel) {
        if channel !== new { channel?.close() }
        channel = new
        run { $0.connect(at: $1) }
    }

    public func received(_ data: Data, from sender: any LinkChannel) {
        // A message of an earlier connection, or one this app doesn't know.
        guard sender === channel, let message = LinkMessage(data) else { return }
        run { $0.receive(message, on: $0.connection, at: $1) }
    }

    public func closed(_ old: any LinkChannel) {
        guard old === channel else { return }
        channel = nil
        run { $0.disconnect(at: $1) }
    }

    /// The device locks, or the app is no longer in front: the running clock stops, and the connection goes.
    public func leave() {
        let old = channel
        channel = nil
        run { $0.disconnect(at: $1) }
        old?.close()
    }

    /// Returns once everything so far has been saved and sent.
    public func finishWork() async { await work?.value }

    // MARK: What the player does

    public func invite(side: Side, control: TimeControl?, start: Position?) {
        perform(.invite(side: side, control: control, start: start))
    }

    /// Asks to go on with an unfinished game.
    public func resume(_ id: String) { perform(.resume(id: id)) }
    public func withdraw() { perform(.withdraw) }
    public func accept() { perform(.accept) }
    public func decline() { perform(.decline) }

    public func play(_ move: Move) throws(GameState.EventError) {
        guard let game = machine.current else { throw .paused }
        if game.isOver { throw .over }
        guard isLive else { throw .paused }
        guard isYourTurn else { throw .notYourTurn }
        var tried = game.game
        do { try tried.play(move) } catch { throw .illegal }
        perform(.move(move))
    }

    public func resign() { perform(.resign) }
    public func offerDraw() { perform(.offerDraw) }
    public func acceptDraw() { perform(.acceptDraw) }
    public func declineDraw() { perform(.declineDraw) }
    public func finishLater() { perform(.finishLater) }

    private func perform(_ action: LinkAction) {
        run { $0.perform(action, at: $1) }
    }

    // MARK: Behind it

    private func run(_ body: (inout LinkMachine, Duration) -> [LinkEffect]) {
        let used = channel
        let effects = body(&machine, timer.now)
        // The machine has given the connection up.
        if effects.contains(where: { if case .close = $0 { true } else { false } }) { channel = nil }
        publish()
        carryOut(effects, over: used)
        watch()
    }

    /// One after the other, so that an event is saved before it's sent.
    private func carryOut(_ effects: [LinkEffect], over channel: (any LinkChannel)?) {
        guard !effects.isEmpty else { return }
        work = Task { [previous = work, store, weak self] in
            await previous?.value
            for effect in effects {
                do {
                    switch effect {
                    case .save(let game):
                        try await store.save(game.record)
                        self?.saved(true)
                    case .discard(let id): try await store.discard(id)
                    case .remember(let memory): try await store.remember(memory)
                    case .send(let message): if let data = message.encoded() { channel?.send(data) }
                    case .close: channel?.close()
                    }
                } catch {
                    self?.saved(false)
                }
            }
        }
    }

    private func saved(_ isSaved: Bool) {
        guard isUnsaved == isSaved else { return }
        isUnsaved = !isSaved
        onChange?()
    }

    private func publish() {
        var changed = false
        func set<T: Equatable>(_ path: ReferenceWritableKeyPath<LinkedSession, T>, _ value: T) {
            guard self[keyPath: path] != value else { return }
            self[keyPath: path] = value
            changed = true
        }
        let game = machine.current
        if game != shown {
            shown = game
            state = game.flatMap { try? GameState(start: $0.start, control: $0.control, log: $0.logText, left: $0.left, now: $0.clocks) }
            changed = true
        }
        set(\.gameID, game?.id)
        set(\.human, game.map { machine.side(in: $0) })
        set(\.isOpen, machine.memory.open != nil)
        set(\.isConnected, machine.isReady)
        set(\.isLive, machine.isLive)
        set(\.isYourTurn, machine.isMyTurn)
        set(\.isClockRunning, machine.isClockRunning)
        set(\.invitation, machine.incoming)
        set(\.isInviting, machine.outgoing != nil)
        set(\.drawOffered, machine.drawOffered)
        set(\.drawPending, machine.drawPending)
        set(\.updateNeeded, machine.updateNeeded)
        if changed { onChange?() }
    }

    /// Wakes the machine when it next has something to do.
    private func watch() {
        let next = machine.nextWake.map { max($0, timer.now + .milliseconds(1)) }
        guard next != alarmAt else { return }
        alarm?.cancel()
        alarm = nil
        alarmAt = next
        guard let next else { return }
        alarm = Task { [timer, weak self] in
            try? await timer.sleep(until: next)
            guard !Task.isCancelled, let self else { return }
            alarmAt = nil
            run { $0.tick(at: $1) }
        }
    }
}
