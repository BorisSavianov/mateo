import ChessCore

/// The opponent that plays like a person of a chosen strength, in its natural style.
public struct ComputerOpponent: Sendable {
    public enum Failure: Error { case noMove }

    public let maia: Maia
    /// Maia-3's setting, which stands for the rating of both sides.
    public let setting: Int
    /// The opening it follows for as long as you do, or none.
    public let opening: [Move]

    public init(maia: Maia, setting: Int, opening: [Move] = []) {
        self.maia = maia
        self.setting = setting
        self.opening = opening
    }

    /// The same game, log and ID always give the same move. `likeliest` is the chance of the likeliest move.
    public func reply(id: String, log: String, game: Game) async throws -> (move: Move, likeliest: Double) {
        if let move = MoveChoice.book(game, opening: opening) { return (move, 1) }
        let chances = MoveChoice.farAhead(try await maia.chances(in: game, player: setting, opponent: setting), in: game)
        guard let move = MoveChoice.draw(chances, number: MoveChoice.number(id: id, log: log)) else { throw Failure.noMove }
        return (move, chances.map(\.chance).max() ?? 1)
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
    public static func setting(forLabel label: Int) -> Int {
        guard let upper = labels.firstIndex(where: { $0.1 >= label }) else { return labels.last!.0 }
        guard upper > 0 else { return labels[0].0 }
        let (low, high) = (labels[upper - 1], labels[upper])
        return Int((Double(low.0) + Double((label - low.1) * (high.0 - low.0)) / Double(high.1 - low.1)).rounded())
    }
}
