import ChessCore

/// What an opponent needs to answer.
public struct ReplyRequest: Sendable, Equatable {
    public let id: String
    /// The whole log. A reply counts only while the game's log is still this one.
    public let log: String
    /// The current line.
    public let game: Game
    /// Milliseconds left on the opponent's clock, or nil without one.
    public let remaining: Int?

    public init(id: String, log: String, game: Game, remaining: Int?) {
        self.id = id
        self.log = log
        self.game = game
        self.remaining = remaining
    }
}

public struct Reply: Sendable, Equatable {
    public let move: Move
    /// The chance of the likeliest move, from 0 to 1. The natural pace follows from it.
    public let likeliest: Double

    public init(move: Move, likeliest: Double) {
        self.move = move
        self.likeliest = likeliest
    }
}

public protocol Opponent: Sendable {
    func reply(to request: ReplyRequest) async throws -> Reply
    /// Whether it takes the draw you offer on your turn.
    func acceptsDraw(in game: Game) async throws -> Bool
    /// Whether it gives this game up, on its own turn.
    func resigns(in game: Game) async throws -> Bool
}

extension Opponent {
    public func acceptsDraw(in game: Game) async throws -> Bool { false }
    public func resigns(in game: Game) async throws -> Bool { false }
}

public enum Pace: String, Sendable, CaseIterable {
    case natural, instant

    /// How long after your move the reply comes: 0.7 seconds, plus up to 4.3 if no single move stands out,
    /// and never more than a fortieth of the remaining milliseconds. The search is part of it.
    public func wait(likeliest: Double, remaining: Int?) -> Duration {
        guard self == .natural else { return .zero }
        let wait = 700 + Int((4300 * (1 - min(max(likeliest, 0), 1))).rounded())
        return .milliseconds(min(wait, remaining.map { $0 / 40 } ?? wait))
    }
}

/// A game as it's saved after every change.
public struct GameSnapshot: Sendable, Equatable {
    public let id: String
    public let log: String
    public let left: [Int?]
    public let now: Clocks?
    /// For each hint, the number of events in the log when it was shown.
    public let aids: [Int]
}

public protocol GameStore: Sendable {
    func save(_ snapshot: GameSnapshot) async throws
}

/// A steady timer. Tests bring their own.
public protocol GameTimer: Sendable {
    var now: Duration { get }
    func sleep(until time: Duration) async throws
}

/// The system's steady timer. It stands still while the device sleeps, so sleep costs nobody time.
public struct SystemTimer: GameTimer {
    private let clock = SuspendingClock()
    private let origin: SuspendingClock.Instant

    public init() { origin = clock.now }

    public var now: Duration { origin.duration(to: clock.now) }

    public func sleep(until time: Duration) async throws {
        try await clock.sleep(until: origin.advanced(by: time), tolerance: .zero)
    }
}
