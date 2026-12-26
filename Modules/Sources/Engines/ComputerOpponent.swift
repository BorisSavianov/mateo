import ChessCore

/// The opponent that plays like a person of a chosen strength, in one of four styles.
public struct ComputerOpponent: Sendable {
    public enum Failure: Error { case noMove }

    public let maia: Maia
    /// Maia-3's setting, which stands for the rating of both sides.
    public let setting: Int
    /// The tricky style asks it about each move. Without it, tricky plays like natural.
    public let stockfish: Stockfish?
    public let style: Style
    /// The opening it follows for as long as you do, or none.
    public let opening: [Move]

    public init(maia: Maia, stockfish: Stockfish? = nil, setting: Int, style: Style = .natural, opening: [Move] = []) {
        self.maia = maia
        self.stockfish = stockfish
        self.setting = setting
        self.style = style
        self.opening = opening
    }

    /// The same game, log and ID always give the same move. `likeliest` is the chance of the likeliest move.
    public func reply(id: String, log: String, game: Game) async throws -> (move: Move, likeliest: Double) {
        if let move = MoveChoice.book(game, opening: opening) { return (move, 1) }
        let natural = try await maia.chances(in: game, player: setting, opponent: setting)
        let chances = MoveChoice.farAhead(try await styled(natural, in: game), in: game)
        guard let move = MoveChoice.draw(chances, number: MoveChoice.number(id: id, log: log)) else { throw Failure.noMove }
        // The pace follows from how clear the move is to a person, whatever the style makes of it.
        return (move, natural.map(\.chance).max() ?? 1)
    }

    private func styled(_ chances: [MoveChance], in game: Game) async throws -> [MoveChance] {
        guard style == .tricky else { return StyleRules.shifted(chances, in: game.position, style) }
        guard let stockfish else { return chances }
        return StyleRules.tricky(chances, gains: try await gains(chances, in: game, stockfish))
    }

    /// For each plausible move that doesn't end the game: the winning chance after it, and after the reply this
    /// opponent finds most natural.
    private func gains(_ chances: [MoveChance], in game: Game, _ stockfish: Stockfish) async throws -> [Int: StyleRules.Gain] {
        var asked: [(index: Int, after: Position, answered: Game)] = []
        for index in StyleRules.plausible(chances) {
            var next = game
            try next.play(chances[index].move)
            guard next.outcome == nil else { continue }
            let after = next.position
            guard let reply = try await maia.chances(in: next, player: setting, opponent: setting).max(by: { $0.chance < $1.chance }) else { continue }
            try next.play(reply.move)
            asked.append((index, after, next))
        }
        return try await withThrowingTaskGroup(of: (Int, StyleRules.Gain).self) { group in
            for entry in asked {
                group.addTask {
                    async let theirs = stockfish.winningChance(in: entry.after, nodes: StyleRules.nodes)
                    let then: Double = switch entry.answered.outcome?.result {
                    case nil: try await stockfish.winningChance(in: entry.answered.position, nodes: StyleRules.nodes)
                    case .draw: 50
                    default: 0 // the reply was mate
                    }
                    return (entry.index, (now: 100 - (try await theirs), then: then))
                }
            }
            return try await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }
}

extension ComputerOpponent {
    /// The rating shown for each of Maia-3's settings: a first estimate on Chess.com's rapid scale (data
    /// reference, section 13).
    private static let labels = [(600, 600), (800, 750), (1000, 925), (1200, 1150), (1400, 1250), (1600, 1400), (1800, 1550),
                                 (2000, 1750), (2200, 2050)]

    /// The ratings you can choose from.
    public static let strengths = stride(from: 600, through: 2050, by: 50)

    /// The setting for a chosen rating, read from the table between its points in a straight line.
    public static func setting(forLabel label: Int, style: Style = .natural) -> Int {
        let label = label - style.bonus
        guard let upper = labels.firstIndex(where: { $0.1 >= label }) else { return labels.last!.0 }
        guard upper > 0 else { return labels[0].0 }
        let (low, high) = (labels[upper - 1], labels[upper])
        return Int((Double(low.0) + Double((label - low.1) * (high.0 - low.0)) / Double(high.1 - low.1)).rounded())
    }
}
