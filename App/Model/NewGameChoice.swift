import ChessCore
import Engines
import GameSession
import Storage

/// What the New game screen is set to. It's kept, so the next game starts from the same choices.
struct NewGameChoice: Equatable {
    enum Strength: Hashable {
        case about(Int), stockfish

        /// The stops on the ruler: the last one is Stockfish at full strength (A-038). `shift` moves all labels (A-017).
        static func all(shift: Double = 0) -> [Strength] {
            (shift == 0 ? Array(ComputerOpponent.strengths) : ComputerOpponent.strengths(shift: shift)).map(Strength.about) + [.stockfish]
        }

        /// The nearest strength there is, once the labels have moved.
        func among(_ offered: [Strength]) -> Strength {
            guard case .about(let label) = self, !offered.contains(self) else { return self }
            return offered.min { $0.distance(to: label) < $1.distance(to: label) } ?? self
        }

        private func distance(to label: Int) -> Int { if case .about(let own) = self { abs(own - label) } else { .max } }
    }

    var strength = Strength.about(1000)
    var style = Style.natural
    /// nil is either, drawn when the game starts.
    var side: Side?
    /// nil is no clock.
    var clock: TimeControl? = .preselected
    /// The moves to practise against, or nil for any.
    var opening: [Move]?

    init() {}

    /// Reads the settings' entry `new` (data reference, section 5). What's missing or unknown stays at its default.
    init(_ json: JSON?) {
        switch json?["strength"] {
        case .string("stockfish")?: strength = .stockfish
        case let value?: if let label = value.int, (300...3000).contains(label), label % 50 == 0 { strength = .about(label) }
        case nil: break
        }
        style = json?["style"]?.string.flatMap(Style.init) ?? .natural
        side = switch json?["side"]?.string { case "w": .white; case "b": .black; default: nil }
        switch json?["clock"] {
        case .null?: clock = nil
        case .string(let notation)?: clock = TimeControl(notation) ?? .preselected
        default: break
        }
        opening = json?["opening"]?.string.flatMap(Self.line)
    }

    /// The whole line, or nothing if any of it isn't a legal move.
    private static func line(_ text: String) -> [Move]? {
        var game = Game()
        for word in text.split(separator: " ") {
            guard let move = Move(uci: word), (try? game.play(move)) != nil else { return nil }
        }
        return game.moves.isEmpty ? nil : game.moves
    }

    /// What this version doesn't know keeps its value until you choose something else.
    func json(over old: JSON?) -> JSON {
        var entries: [String: JSON] = [:]
        if case .object(let kept)? = old { entries = kept }
        let before = NewGameChoice(old)
        func set(_ key: String, _ value: JSON, unchanged: Bool) {
            if entries[key] == nil || !unchanged { entries[key] = value }
        }
        let strength: JSON = switch self.strength { case .about(let label): .int(label); case .stockfish: .string("stockfish") }
        set("strength", strength, unchanged: self.strength == before.strength)
        set("style", .string(style.rawValue), unchanged: style == before.style)
        set("side", side.map { .string($0 == .white ? "w" : "b") } ?? .null, unchanged: side == before.side)
        set("clock", clock.map { .string($0.notation) } ?? .null, unchanged: clock == before.clock)
        set("opening", opening.map { .string($0.map(\.uci).joined(separator: " ")) } ?? .null, unchanged: opening == before.opening)
        return .object(entries)
    }

    /// The computer as the game's record names it. Stockfish has neither a style nor an opening.
    func computer(pace: Pace, shift: Double = 0) -> ComputerPlayer {
        guard case .about(let label) = strength else { return .stockfish }
        return ComputerPlayer(setting: ComputerOpponent.setting(forLabel: label, style: style, shift: shift), label: label, style: style.rawValue,
                              opening: opening?.map(\.uci), pace: pace.rawValue)
    }
}
