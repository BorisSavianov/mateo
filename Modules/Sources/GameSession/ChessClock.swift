/// The clock beside a real board. Each player presses their own half when they've moved. Like a game, it changes
/// only through what happens to it, at times read off a steady timer that the caller chooses.
public struct ChessClock: Sendable, Equatable {
    public enum Player: Int, Sendable, CaseIterable {
        case near, far
        public var other: Player { self == .near ? .far : .near }
    }
    public enum Phase: Sendable, Equatable {
        /// Whoever presses first starts the other one's time.
        case ready
        case running(Player)
        case paused(Player)
        /// This player's time ran out.
        case over(Player)
    }

    public let control: TimeControl
    public private(set) var phase = Phase.ready
    public private(set) var moves = [0, 0]
    /// What was left when the running clock was last started or stopped. Exact, so that hundreds of presses
    /// don't add up to an error.
    private var banked: [Duration]
    private var runningSince: Duration?

    public init(control: TimeControl) {
        self.control = control
        banked = [.seconds(control.base), .seconds(control.base)]
    }

    /// A kept clock. One that was running comes back paused.
    public init?(control: TimeControl, left: [Int], moves: [Int], turn: Player?) {
        guard left.count == 2, moves.count == 2, left.allSatisfy({ (0...86_400_000).contains($0) }), moves.allSatisfy({ $0 >= 0 }) else { return nil }
        self.init(control: control)
        guard let turn else { return }
        banked = left.map { .milliseconds($0) }
        self.moves = moves
        guard left[turn.other.rawValue] > 0 else { return nil }
        phase = left[turn.rawValue] == 0 ? .over(turn) : .paused(turn)
    }

    public var isUnderWay: Bool {
        switch phase { case .running, .paused: true; case .ready, .over: false }
    }

    /// Whose turn it is, once the clock has been started.
    public var turn: Player? {
        switch phase { case .ready: nil; case .running(let player), .paused(let player), .over(let player): player }
    }

    public func left(_ player: Player, at time: Duration) -> Duration {
        guard case .running(player) = phase, let runningSince else { return banked[player.rawValue] }
        return max(.zero, banked[player.rawValue] - (time - runningSince))
    }

    public func milliseconds(_ player: Player, at time: Duration) -> Int {
        // Rounded up, so that zero means zero.
        Int((left(player, at: time) / .milliseconds(1)).rounded(.up))
    }

    /// When the running time reaches zero.
    public var deadline: Duration? {
        guard case .running(let player) = phase, let runningSince else { return nil }
        return runningSince + banked[player.rawValue]
    }

    /// A player presses their half. Says whether that did anything.
    @discardableResult
    public mutating func press(_ player: Player, at time: Duration) -> Bool {
        expire(at: time)
        switch phase {
        case .ready:
            phase = .running(player.other)
        case .running(player):
            banked[player.rawValue] = left(player, at: time) + .seconds(control.increment)
            moves[player.rawValue] += 1
            phase = .running(player.other)
        case .paused(player):
            phase = .running(player)
        case .running, .paused, .over:
            return false
        }
        runningSince = time
        return true
    }

    public mutating func pause(at time: Duration) {
        expire(at: time)
        guard case .running(let player) = phase else { return }
        banked[player.rawValue] = left(player, at: time)
        runningSince = nil
        phase = .paused(player)
    }

    /// Stops both sides if the running time has reached zero. Says whether it did.
    @discardableResult
    public mutating func expire(at time: Duration) -> Bool {
        guard case .running(let player) = phase, let deadline, time >= deadline else { return false }
        banked[player.rawValue] = .zero
        runningSince = nil
        phase = .over(player)
        return true
    }
}
