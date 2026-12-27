import ChessCore
import Engines
import Foundation
import Review

/// What a review works with: an engine and Maia-3, and how to give their memory back.
struct ReviewTools: Sendable {
    let engine: any ReviewEngine
    let players: any ReviewPlayers
    let close: @Sendable () async -> Void

    /// Stockfish and Maia-3 as the app has them. Stockfish is opened for each run and closed after it, so that
    /// its memory comes back.
    static func device(maia: MaiaLoader, done: @escaping @Sendable () async -> Void) async throws -> ReviewTools {
        guard let network = Bundle.main.url(forResource: "nn-1a298aa575a0", withExtension: "nnue") else {
            throw EngineError.networkMissing
        }
        // Checking and loading the network takes long enough to be felt on the main thread.
        let engine = try await Task.detached { try Stockfish(network: network, searches: ReviewSettings().width) }.value
        return ReviewTools(engine: StockfishJudge(engine: engine), players: MaiaJudge(loader: maia), close: {
            await engine.close()
            await done()
        })
    }
}

/// Stockfish as a review asks it. Its searches give way to anything a game needs, and keep to the efficient cores
/// while the device is hot (D-039): about three times as slow, with the same answers.
struct StockfishJudge: ReviewEngine {
    let engine: Stockfish

    func lines(of position: Position, count: Int, nodes: Int) async throws -> [ScoredLine] {
        let hot = ProcessInfo.processInfo.thermalState == .serious || ProcessInfo.processInfo.thermalState == .critical
        let result = try await engine.search(position, nodes: nodes, lines: count, priority: .background, saving: hot)
        let side = position.sideToMove
        return result.lines.map { line in
            let score: Score = switch line.score {
            case .centipawns(let value): Score(centipawns: value, for: side)
            case .mate(let plies): Score(mateInHalfMoves: plies, for: side)
            }
            return ScoredLine(score: score, moves: line.moves)
        }
    }
}

struct MaiaJudge: ReviewPlayers {
    let loader: MaiaLoader

    func chances(after positions: [Position], player: Int, opponent: Int) async throws -> [Move: Double] {
        let chances = try await loader.maia().chances(after: positions, player: player, opponent: opponent)
        return Dictionary(chances.map { ($0.move, $0.chance) }, uniquingKeysWith: { first, _ in first })
    }
}
