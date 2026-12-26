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
