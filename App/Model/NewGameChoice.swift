import ChessCore
import Engines
import GameSession
import Storage

/// What the New game screen is set to. It's kept, so the next game starts from the same choices.
struct NewGameChoice: Equatable {
    var strength = 1000
    /// nil is either, drawn when the game starts.
    var side: Side?
    /// nil is no clock.
    var clock: TimeControl? = .preselected

    init() {}

    /// Reads the settings' entry `new` (data reference, section 5). What's missing or unknown stays at its default.
    init(_ json: JSON?) {
        if let strength = json?["strength"]?.int, ComputerOpponent.strengths.contains(strength) { self.strength = strength }
        side = switch json?["side"]?.string { case "w": .white; case "b": .black; default: nil }
        switch json?["clock"] {
        case .null?: clock = nil
        case .string(let notation)?: clock = TimeControl(notation) ?? .preselected
        default: break
        }
    }

    /// Keys of later milestones, such as the style, keep their values.
    func json(over old: JSON?) -> JSON {
        var entries: [String: JSON] = ["style": .string("natural"), "opening": .null]
        if case .object(let kept)? = old { entries.merge(kept) { $1 } }
        entries["strength"] = .int(strength)
        entries["side"] = side.map { .string($0 == .white ? "w" : "b") } ?? .null
        entries["clock"] = clock.map { .string($0.notation) } ?? .null
        return .object(entries)
    }
}
