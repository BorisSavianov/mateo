import ChessCore
import Foundation

/// The computer as a player, as it was when the game began.
public struct ComputerPlayer: Sendable, Equatable {
    public var engine: String
    public var setting: Int
    /// The rating shown.
    public var label: Int
    public var style: String
    /// The chosen opening's moves, or nil for any.
    public var opening: [String]?
    public var pace: String

    /// Stockfish at full strength. It has no setting, label or style.
    public static let stockfish = ComputerPlayer(engine: "stockfish-19", setting: 0, label: 0)
    public var isStockfish: Bool { engine.hasPrefix("stockfish") }

    public init(engine: String = "maia3-23m-1", setting: Int, label: Int, style: String = "natural", opening: [String]? = nil,
                pace: String = "natural") {
        self.engine = engine
        self.setting = setting
        self.label = label
        self.style = style
        self.opening = opening
        self.pace = pace
    }

    init?(_ json: JSON?) {
        guard let engine = json?["engine"]?.string else { return nil }
        if engine.hasPrefix("stockfish") {
            self.init(engine: engine, setting: 0, label: 0)
            return
        }
        guard let setting = json?["setting"]?.int, let label = json?["label"]?.int else { return nil }
        self.init(engine: engine, setting: setting, label: label, style: json?["style"]?.string ?? "natural",
                  opening: json?["opening"]?.string?.split(separator: " ").map(String.init), pace: json?["pace"]?.string ?? "natural")
    }

    var json: JSON {
        if isStockfish { return .object(["engine": .string(engine)]) }
        return .object(["engine": .string(engine), "setting": .int(setting), "label": .int(label), "style": .string(style),
                 "opening": opening.map { .string($0.joined(separator: " ")) } ?? .null, "pace": .string(pace)])
    }
}

/// One game as it's kept and synced (data reference, section 3).
public struct GameRecord: Sendable, Equatable {
    public enum Kind: String, Sendable { case computer, devices, imported = "import", board, friend }
    public struct Unreadable: Error {}

    /// The highest format this app knows. Records say the lowest an app must know to change them: 2 for a game
    /// with a friend, which 1.0 holds back, and `first` for everything else.
    static let format = 2
    static let first = 1

    public private(set) var json: JSON
    public let id: String

    public init(_ data: Data) throws { try self.init(JSON(data)) }

    init(_ json: JSON) throws {
        // An emptied game keeps only a trace, without a log (section 3).
        guard case .object = json, json["v"]?.int != nil, let id = json["id"]?.string,
              json["log"]?.string != nil || json["gone"]?.bool == true else { throw Unreadable() }
        self.json = json
        self.id = id
    }

    /// A new game. It's kept from its first move on.
    public static func againstComputer(id: String = newID(), begun: Date, zone: TimeZone = .current, start: String? = nil, clock: String?,
                                       human: Side, computer: ComputerPlayer) -> GameRecord {
        let you = JSON.object([:]), white = human == .white, never = Stamp.never.json
        let time = Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: zone)
        var all: [String: JSON] = [:]
        all["v"] = .int(first)
        all["id"] = .string(id)
        all["of"] = .null
        all["kind"] = .string(Kind.computer.rawValue)
        all["begun"] = .string(begun.formatted(time))
        all["start"] = start.map(JSON.string) ?? .null
        all["white"] = white ? you : computer.json
        all["black"] = white ? computer.json : you
        all["clock"] = clock.map(JSON.string) ?? .null
        all["log"] = .string("")
        all["left"] = .array([])
        all["now"] = .null
        all["aids"] = .array([])
        all["played"] = never
        all["notes"] = .object(["you": .array([.string(white ? "w" : "b"), never])])
        all["del"] = .object(["on": .bool(false), "at": never, "seen": .null])
        return try! GameRecord(.object(all))
    }

    /// A new game with the same choices.
    public func again(id: String = newID(), begun: Date) -> GameRecord? {
        guard let you, let computer else { return nil }
        return .againstComputer(id: id, begun: begun, start: start, clock: clock, human: you, computer: computer)
    }

    /// 32 random hex digits.
    public static func newID() -> String {
        (0..<16).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max)) }.joined()
    }

    public mutating func set(_ key: String, _ value: JSON) {
        guard case .object(var object) = json, key != "id" else { return }
        object[key] = value
        json = .object(object)
    }

    public var kind: Kind? { json["kind"]?.string.flatMap(Kind.init) }
    public var begun: String? { json["begun"]?.string }
    /// The starting position as FEN, or nil for the usual one.
    public var start: String? { json["start"]?.string }
    public var clock: String? { json["clock"]?.string }
    public var log: String { json["log"]?.string ?? "" }
    public var left: [Int?] { json["left"]?.array?.map(\.int) ?? [] }
    /// Both clocks at the last save, White's first.
    public var now: [Int]? { json["now"]?.array?.compactMap(\.int) }
    public var played: Stamp { Stamp(json["played"]) ?? .never }
    /// For each hint, the number of events in the log when it was shown.
    public var aids: [Int] { json["aids"]?.array?.compactMap(\.int) ?? [] }
    public var hasAids: Bool { json["aids"]?.array?.isEmpty == false }
    public var computer: ComputerPlayer? { ComputerPlayer(json["white"]) ?? ComputerPlayer(json["black"]) }

    public var you: Side? {
        switch json["notes"]?["you"]?.array?.first?.string {
        case "w": .white
        case "b": .black
        default: nil
        }
    }

    var events: [Substring] { log.split(separator: " ") }

    /// The result and its reason as written, such as `1-0` and `checkmate`.
    var end: (result: String, reason: String)? {
        guard let parts = events.last?.split(separator: ":"), parts.count == 2 else { return nil }
        return (String(parts[0]), String(parts[1]))
    }

    /// Imported games and games from the board count as finished from the start. So does a game with a friend:
    /// once the call ends it can't go on, whether or not it has a result.
    public var isFinished: Bool { end != nil || kind == .imported || kind == .board || kind == .friend }
    public var hasTakeback: Bool { events.contains { $0.hasPrefix("<") } }

    /// How many moves the current line has, one for each side's move.
    public var halfMoves: Int {
        events.reduce(0) { $1.hasPrefix("<") ? $0 - (Int($1.dropFirst()) ?? 0) : $1.contains(":") ? $0 : $0 + 1 }
    }

    public var isDeleted: Bool { json["del"]?["on"]?.bool == true }
    /// Only a trace is left of a game that was deleted for good.
    var isEmptied: Bool { json["gone"]?.bool == true }

    /// What a deletion remembers of a game (section 8).
    var seen: String { Merge.seen(json) }
}
