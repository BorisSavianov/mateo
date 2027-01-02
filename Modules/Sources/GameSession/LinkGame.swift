import ChessCore
import Foundation

/// A game over the link, between your devices or with a friend, as its record keeps it (data reference,
/// section 3). Every event is checked against the rules, and the keys this file doesn't work with stay as they are.
public struct LinkGame: Sendable, Equatable {
    /// Who plays over the link: your own two devices, or you and a friend.
    public enum Play: String, Sendable {
        case devices, friend

        /// What `white` or `black` says for the host's player and for the guest's.
        var players: (key: String, host: String, guest: String) {
            self == .devices ? ("device", "mac", "iphone") : ("friend", "host", "guest")
        }
        /// The lowest format an app must know for this record. 1.0 holds a friend's game back.
        var format: Int { self == .devices ? 1 : 2 }
    }

    public let play: Play
    public let id: String
    public let start: Position
    public let control: TimeControl?
    /// The side the host's player has.
    public let hostSide: Side
    public private(set) var game: Game
    public private(set) var log: [GameEvent] = []
    public private(set) var left: [Int?] = []
    /// Both clocks, as each player's own device last gave them.
    public internal(set) var clocks: Clocks
    /// The record without `log`, `left` and `now`.
    private var rest: Data

    public var isOver: Bool { game.outcome != nil }
    /// A game is saved from its first move.
    public var hasMoves: Bool { !game.moves.isEmpty }
    public var turn: Side { game.position.sideToMove }
    public var logText: String { log.map(\.text).joined(separator: " ") }

    /// Nil if it isn't a game over the link, or its events don't follow the rules.
    public init?(record: Data) {
        guard var all = Self.object(record), let id = all["id"] as? String, !id.isEmpty, all["v"] is Int,
              let play = (all["kind"] as? String).flatMap(Play.init), let text = all["log"] as? String,
              let times = all["left"] as? [Any] else { return nil }
        let players = play.players
        guard let white = (all["white"] as? [String: Any])?[players.key] as? String,
              let black = (all["black"] as? [String: Any])?[players.key] as? String,
              Set([white, black]) == [players.host, players.guest] else { return nil }
        var start = Position.start
        if let fen = all["start"] as? String {
            guard let position = Self.position(fen) else { return nil }
            start = position
        }
        var control: TimeControl?
        if let notation = all["clock"] as? String {
            guard let read = TimeControl(notation) else { return nil }
            control = read
        }
        let now = (all["now"] as? [Any])?.compactMap { $0 as? Int }
        for key in ["log", "left", "now"] { all[key] = nil }
        guard let rest = Self.data(all) else { return nil }
        self.init(play: play, id: id, start: start, control: control, hostSide: white == players.host ? .white : .black, rest: rest)
        let words = text.split(separator: " ")
        guard words.count == times.count else { return nil }
        for (word, time) in zip(words, times) {
            // A move that ends the game by rule is followed by its end, which `add` has added with the move.
            if log.count > left.count { return nil }
            guard let event = GameEvent(word) else { return nil }
            if case .end = event, isOver, log.last == event { continue }
            guard add(event, left: time as? Int) else { return nil }
        }
        guard log.count == words.count else { return nil }
        if control != nil, let now, now.count == 2, now[0] >= 0, now[1] >= 0 { clocks = Clocks(white: now[0], black: now[1]) }
    }

    private init(play: Play, id: String, start: Position, control: TimeControl?, hostSide: Side, rest: Data) {
        self.play = play
        self.id = id
        self.start = start
        self.control = control
        self.hostSide = hostSide
        self.rest = rest
        game = Game(start: start)
        let full = (control?.base ?? 0) * 1000
        clocks = Clocks(white: full, black: full)
    }

    /// A new game, made by the host.
    static func new(play: Play = .devices, id: String, begun: String, hostSide: Side, clock: String?, start: String?) -> LinkGame? {
        let players = play.players
        let host = [players.key: players.host], guest = [players.key: players.guest], never: [Any] = [0, ""]
        let record: [String: Any] = [
            "v": play.format, "id": id, "of": NSNull(), "kind": play.rawValue, "begun": begun, "start": start as Any? ?? NSNull(),
            "white": hostSide == .white ? host : guest, "black": hostSide == .white ? guest : host,
            "clock": clock as Any? ?? NSNull(), "log": "", "left": [Any](), "now": NSNull(), "aids": [Any](), "played": never,
            "notes": [String: Any](), "del": ["on": false, "at": never, "seen": NSNull()] as [String: Any],
        ]
        return data(record).flatMap { LinkGame(record: $0) }
    }

    /// The whole record.
    public var record: Data { encoded(without: []) }
    /// The record the host sends: without your notes and the review.
    var official: Data { encoded(without: ["notes", "review"]) }

    private func encoded(without keys: [String]) -> Data {
        var all = Self.object(rest) ?? [:]
        all["log"] = logText
        all["left"] = left.map { $0 as Any? ?? NSNull() }
        all["now"] = control == nil ? NSNull() : [clocks.white, clocks.black] as Any
        for key in keys { all[key] = nil }
        return Self.data(all) ?? Data()
    }

    /// The host's keys replace ours. What it doesn't send, such as your notes, stays.
    mutating func replace(with official: LinkGame) {
        var all = Self.object(rest) ?? [:]
        all.merge(Self.object(official.rest) ?? [:]) { $1 }
        self = official
        rest = Self.data(all) ?? official.rest
    }

    /// Says which side is you, in a game with a friend: unlike your devices, the record alone can't tell.
    mutating func mark(you side: Side) {
        var all = Self.object(rest) ?? [:]
        all["notes"] = ["you": [side == .white ? "w" : "b", [0, ""]] as [Any]]
        rest = Self.data(all) ?? rest
    }

    /// Who the event is made by: the mover, the one who resigns or runs out of time, and for a draw the host,
    /// which records it.
    func maker(of event: GameEvent) -> Side {
        if case .end(let outcome) = event {
            if outcome.reason == .resignation { return outcome.result == .white ? .black : .white }
            if outcome.reason == .agreement { return hostSide }
        }
        return turn
    }

    /// Adds an event with the maker's clock after it. False, and nothing changes, if the rules don't allow it.
    /// An end by rule is added with its move. There are no takebacks between your devices.
    mutating func add(_ event: GameEvent, left time: Int?) -> Bool {
        guard !isOver, time ?? 0 >= 0 else { return false }
        let maker = maker(of: event)
        var next = game
        switch event {
        case .move(let move):
            guard (try? next.play(move)) != nil else { return false }
        case .end(let outcome):
            switch outcome.reason {
            case .resignation: next.resign(maker)
            case .time, .timeMaterial: next.flag(maker)
            case .agreement: next.agreeDraw()
            default: return false
            }
            guard next.outcome == outcome else { return false }
        case .takeback:
            return false
        }
        if control != nil, let time { clocks[maker] = time }
        game = next
        log.append(event)
        if case .move = event {
            left.append(control == nil ? nil : clocks[maker])
            if let outcome = game.outcome {
                log.append(.end(outcome))
                left.append(nil)
            }
        } else {
            left.append(nil)
        }
        return true
    }

    /// Takes events off the end, which only the guest does, with its own that the host never had.
    mutating func truncate(to count: Int) {
        var shorter = LinkGame(play: play, id: id, start: start, control: control, hostSide: hostSide, rest: rest)
        for index in 0..<min(count, log.count) {
            if case .end(let outcome) = log[index], shorter.game.outcome == outcome, shorter.log.last == log[index] { continue }
            _ = shorter.add(log[index], left: left[index])
        }
        shorter.clocks = clocks
        self = shorter
    }

    /// A FEN from the other device. Huge move counters would crash later, so the text and they have limits.
    private static func position(_ fen: String) -> Position? {
        guard fen.utf8.count <= 100, let position = try? Position(fen: fen),
              position.halfmoveClock <= 1_000, position.fullmoveNumber <= 10_000 else { return nil }
        return position
    }

    static func object(_ data: Data) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] }

    static func data(_ object: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}
