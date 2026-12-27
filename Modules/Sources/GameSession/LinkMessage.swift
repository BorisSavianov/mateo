import ChessCore
import Foundation

/// The link versions an app can speak (data reference, section 11).
public struct LinkVersion: Sendable, Equatable {
    public let link: Int
    public let lowest: Int

    public init(link: Int, lowest: Int) {
        self.link = link
        self.lowest = lowest
    }

    public static let current = LinkVersion(link: 1, lowest: 1)

    public enum Common: Equatable { case use(Int), updateMe, updateOther }

    /// The highest version both know, or whose app is too old.
    public func common(with other: LinkVersion) -> Common {
        if other.link < lowest { return .updateOther }
        if link < other.lowest { return .updateMe }
        return .use(min(link, other.link))
    }
}

/// One message between the Mac and the iPhone, as JSON of at most 256 KB. Records travel as their own JSON, so
/// that keys this app doesn't know stay in them. `pair` belongs to pairing and isn't one of these.
public enum LinkMessage: Sendable, Equatable {
    public enum Invite: Sendable, Equatable {
        /// `side` is the inviter's. `clock` is in PGN's notation, `start` a FEN.
        case new(side: Side, clock: String?, start: String?)
        /// Going on with an unfinished game, with the inviter's record of it.
        case existing(Data)
    }

    case hello(link: Int, lowest: Int, device: String)
    case refuse(updateMe: Bool)
    case mine(game: Data?)
    case game(Data?, open: Bool, inv: Int?)
    case invite(inv: Int, to: Invite)
    case withdraw(inv: Int)
    case declineInvitation(inv: Int)
    case declineDraw(offer: Int)
    case accept(inv: Int, game: Data?)
    case acceptDraw(offer: Int)
    case made(id: String, n: Int, event: String, left: Int?)
    case played(id: String, n: Int, event: String, left: Int?)
    case offer(id: String, offer: Int, n: Int)
    case ping(id: String?, n: Int)
    case leave(id: String)

    public static let limit = 256 * 1024

    /// The record a message carries, if any.
    public var record: Data? {
        switch self {
        case .mine(let game), .game(let game, _, _), .accept(_, let game): game
        case .invite(_, .existing(let game)): game
        default: nil
        }
    }

    /// Nil if it would be larger than a message may be.
    public func encoded() -> Data? {
        var all: [String: Any] = [:]
        func record(_ data: Data?) -> Any { data.flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? NSNull() }
        func optional(_ value: Any?) -> Any { value ?? NSNull() }
        switch self {
        case .hello(let link, let lowest, let device): all = ["k": "hello", "link": link, "lowest": lowest, "device": device]
        case .refuse(let updateMe): all = ["k": "refuse", "why": updateMe ? "update-me" : "update-you"]
        case .mine(let game): all = ["k": "mine", "game": record(game)]
        case .game(let game, let open, let inv): all = ["k": "game", "game": record(game), "open": open, "inv": optional(inv)]
        case .invite(let inv, .new(let side, let clock, let start)):
            all = ["k": "invite", "inv": inv, "side": side == .white ? "w" : "b", "clock": optional(clock), "start": optional(start)]
        case .invite(let inv, .existing(let game)): all = ["k": "invite", "inv": inv, "game": record(game)]
        case .withdraw(let inv): all = ["k": "withdraw", "inv": inv]
        case .declineInvitation(let inv): all = ["k": "no", "inv": inv]
        case .declineDraw(let offer): all = ["k": "no", "offer": offer]
        case .accept(let inv, let game): all = ["k": "yes", "inv": inv, "game": record(game)]
        case .acceptDraw(let offer): all = ["k": "yes", "offer": offer]
        case .made(let id, let n, let event, let left): all = ["k": "made", "id": id, "n": n, "e": event, "left": optional(left)]
        case .played(let id, let n, let event, let left): all = ["k": "played", "id": id, "n": n, "e": event, "left": optional(left)]
        case .offer(let id, let offer, let n): all = ["k": "offer", "id": id, "offer": offer, "n": n]
        case .ping(let id, let n): all = ["k": "ping", "id": optional(id), "n": n]
        case .leave(let id): all = ["k": "leave", "id": id]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .withoutEscapingSlashes]),
              data.count <= Self.limit else { return nil }
        return data
    }

    /// Nil for a kind this app doesn't know, and for anything it can't read. Both are ignored.
    public init?(_ data: Data) {
        guard data.count <= Self.limit, let all = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let kind = all["k"] as? String else { return nil }

        /// A whole number from zero up, or nil.
        func number(_ key: String) -> Int? {
            guard let value = all[key] as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(), !CFNumberIsFloatType(value),
                  let whole = Int(exactly: value), whole >= 0 else { return nil }
            return whole
        }
        func string(_ key: String) -> String? { all[key] as? String }
        func isNull(_ key: String) -> Bool { all[key] == nil || all[key] is NSNull }
        /// The record under `game`: nil if there is none, and a failure if it's something else.
        func record() -> Data?? {
            if isNull("game") { return .some(nil) }
            guard let object = all["game"] as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
            else { return nil }
            return .some(data)
        }

        switch kind {
        case "hello":
            guard let link = number("link"), let lowest = number("lowest"), let device = string("device") else { return nil }
            self = .hello(link: link, lowest: lowest, device: device)
        case "refuse":
            guard let why = string("why"), why == "update-me" || why == "update-you" else { return nil }
            self = .refuse(updateMe: why == "update-me")
        case "mine":
            guard let game = record() else { return nil }
            self = .mine(game: game)
        case "game":
            guard let game = record(), let open = all["open"] as? Bool, isNull("inv") || number("inv") != nil else { return nil }
            self = .game(game, open: open, inv: number("inv"))
        case "invite":
            guard let inv = number("inv"), let game = record() else { return nil }
            if let game {
                self = .invite(inv: inv, to: .existing(game))
            } else {
                guard let side = string("side"), side == "w" || side == "b", isNull("clock") || string("clock") != nil,
                      isNull("start") || string("start") != nil else { return nil }
                self = .invite(inv: inv, to: .new(side: side == "w" ? .white : .black, clock: string("clock"), start: string("start")))
            }
        case "withdraw":
            guard let inv = number("inv") else { return nil }
            self = .withdraw(inv: inv)
        case "no":
            if let inv = number("inv") {
                self = .declineInvitation(inv: inv)
            } else if let offer = number("offer") {
                self = .declineDraw(offer: offer)
            } else {
                return nil
            }
        case "yes":
            if let inv = number("inv") {
                guard let game = record() else { return nil }
                self = .accept(inv: inv, game: game)
            } else if let offer = number("offer") {
                self = .acceptDraw(offer: offer)
            } else {
                return nil
            }
        case "made", "played":
            guard let id = string("id"), let n = number("n"), let event = string("e"), isNull("left") || number("left") != nil else { return nil }
            self = kind == "made" ? .made(id: id, n: n, event: event, left: number("left"))
                : .played(id: id, n: n, event: event, left: number("left"))
        case "offer":
            guard let id = string("id"), let offer = number("offer"), let n = number("n") else { return nil }
            self = .offer(id: id, offer: offer, n: n)
        case "ping":
            guard let n = number("n"), isNull("id") || string("id") != nil else { return nil }
            self = .ping(id: string("id"), n: n)
        case "leave":
            guard let id = string("id") else { return nil }
            self = .leave(id: id)
        default:
            return nil
        }
    }
}
