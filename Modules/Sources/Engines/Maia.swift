import ChessCore
import CoreML

public struct MoveChance: Sendable, Equatable {
    public let move: Move
    /// From 0 to 1. The chances of all legal moves add up to 1.
    public let chance: Double

    public init(move: Move, chance: Double) {
        self.move = move
        self.chance = chance
    }
}

/// Maia-3, which says how likely a player of a rating is to play each move.
public actor Maia {
    public enum Failure: Error { case unexpectedAnswer }

    private let model: MLModel
    private let board: MLMultiArray

    /// Loads the compiled model. It takes about a second, and longer the first time after installing.
    public init(contentsOf url: URL) async throws {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        model = try await MLModel.load(contentsOf: url, configuration: configuration)
        board = try MLMultiArray(shape: [1, 64, 96], dataType: .float16)
    }

    /// The chance of every legal move, for these ratings of the side to move and of the other side.
    public func chances(in game: Game, player: Int, opponent: Int) throws -> [MoveChance] {
        let moves = game.position.legalMoves()
        guard !moves.isEmpty else { return [] }
        board.withUnsafeMutableBufferPointer(ofType: Float16.self) { numbers, _ in
            MaiaInput.fill(numbers, with: MaiaInput.history(of: game))
        }
        let answer = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: [
            "board": board,
            "player": MLMultiArray([Float(player)]),
            "opponent": MLMultiArray([Float(opponent)]),
        ]))
        guard let scores = answer.featureValue(for: "moves")?.shapedArrayValue(of: Float.self)?.scalars,
              scores.count == MaiaInput.scores else { throw Failure.unexpectedAnswer }
        let side = game.position.sideToMove
        let own = moves.map { Double(scores[MaiaInput.index(of: $0, by: side)]) }
        guard let highest = own.max(), highest.isFinite else { throw Failure.unexpectedAnswer }
        let shares = own.map { exp($0 - highest) }, total = shares.reduce(0, +)
        return zip(moves, shares).map { MoveChance(move: $0, chance: $1 / total) }
    }
}
