import Foundation

/// The connection to a friend over a group session (SharePlay), as the game sees it. The system doesn't promise
/// that messages arrive in order, or only once, so each connection numbers them and puts them back in order. It
/// also keeps the game to two people. A plain value: it's told what arrives and who is there, and answers with
/// what to do.
public struct FriendLink: Sendable {
    public enum Effect: Sendable, Equatable {
        /// A new connection with this number. What comes next belongs to it.
        case opened(Int)
        case message(Data)
        /// To this person, or to everyone while it isn't known who the other one is.
        case send(Data, to: UUID?)
        /// The game already has its two players.
        case full
        /// The other player is no longer in the call.
        case gone
    }

    /// More than this waiting for a missing message, and the connection has long been lost.
    private static let held = 64

    /// Whoever started the activity keeps the official game.
    public let isHost: Bool
    public private(set) var other: UUID?
    public private(set) var connection = 0
    public private(set) var isFull = false

    /// Tells this run of the app from an earlier one of the same person.
    private let instance: Int
    private var otherInstance: Int?
    private var next = 0
    private var expected = 0
    private var waiting: [Int: Data] = [:]
    private var turnedAway: Set<UUID> = []

    public init(isHost: Bool, instance: Int = .random(in: 1...Int(Int32.max))) {
        self.isHost = isHost
        self.instance = instance
    }

    /// Starts a connection of our own: at the beginning, and after one was given up.
    public mutating func connect() -> [Effect] {
        guard !isFull else { return [] }
        open(connection + 1)
        return [.opened(connection)]
    }

    /// A message of the game. One written for an earlier connection is dropped.
    public mutating func send(_ message: Data, on number: Int) -> [Effect] {
        guard !isFull, number == connection, let content = try? JSONSerialization.jsonObject(with: message) else { return [] }
        defer { next += 1 }
        return envelope(["c": connection, "n": next, "m": content], to: other)
    }

    public mutating func receive(_ data: Data, from person: UUID) -> [Effect] {
        guard !isFull, let all = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let theirs = all["i"] as? Int, let isTheirHost = all["h"] as? Bool, isTheirHost != isHost else { return [] }
        if all["full"] as? Bool == true {
            guard !isHost else { return [] }
            isFull = true
            return [.full]
        }
        guard let number = all["c"] as? Int, let place = all["n"] as? Int, number > 0, place >= 0, let content = all["m"],
              let message = try? JSONSerialization.data(withJSONObject: content, options: [.sortedKeys, .withoutEscapingSlashes])
        else { return [] }
        if isHost, other != person, other != nil || turnedAway.contains(person) {
            turnedAway.insert(person)
            return envelope(["full": true], to: person)
        }
        var effects: [Effect] = []
        other = person
        // Someone who started afresh counts from one again, so we go past our own number and they follow.
        if theirs != otherInstance {
            otherInstance = theirs
            if number < connection { return connect() }
            if number == connection { (expected, waiting) = (0, [:]) }
        }
        if number > connection {
            open(number)
            effects.append(.opened(number))
        }
        guard number == connection, place >= expected, waiting.count < Self.held else { return effects }
        waiting[place] = message
        while let ready = waiting.removeValue(forKey: expected) {
            effects.append(.message(ready))
            expected += 1
        }
        return effects
    }

    /// Who else is in the call.
    public mutating func present(_ people: Set<UUID>) -> [Effect] {
        guard let other, !people.contains(other) else { return [] }
        self.other = nil
        otherInstance = nil
        return [.gone]
    }

    private mutating func open(_ number: Int) {
        connection = number
        next = 0
        expected = 0
        waiting = [:]
    }

    private func envelope(_ content: [String: Any], to person: UUID?) -> [Effect] {
        var all = content
        all["i"] = instance
        all["h"] = isHost
        guard let data = try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .withoutEscapingSlashes]) else { return [] }
        return [.send(data, to: person)]
    }
}
