import ChessCore
import Engines
import Foundation
import GameSession
import Storage

/// Keeps Maia-3 while a game is on, and gives its memory back when you leave the app.
actor MaiaLoader {
    struct Missing: Error {}
    private var loading: Task<Maia, any Error>?

    func maia() async throws -> Maia {
        let task = loading ?? Task {
            guard let url = Bundle.main.url(forResource: "Maia3", withExtension: "mlmodelc") else { throw Missing() }
            return try await Maia(contentsOf: url)
        }
        loading = task
        do { return try await task.value } catch {
            loading = nil // so that "Try again" does
            throw error
        }
    }

    func release() { loading = nil }
}

/// Keeps Stockfish from its first use until you leave the game or the app.
actor StockfishLoader {
    /// Four searches side by side, for the tricky style. The others use one.
    private static let searches = 4
    private var loading: Task<Stockfish, any Error>?

    func stockfish() async throws -> Stockfish {
        let task = loading ?? Task.detached(priority: .userInitiated) {
            let parts = Stockfish.networkName.split(separator: ".").map(String.init)
            guard let url = Bundle.main.url(forResource: parts[0], withExtension: parts[1]) else { throw EngineError.networkMissing }
            return try Stockfish(network: url, searches: Self.searches)
        }
        loading = task
        do { return try await task.value } catch {
            loading = nil
            throw error
        }
    }

    func release() async {
        guard let task = loading else { return }
        loading = nil
        await (try? task.value)?.close()
    }
}

struct EngineLoaders: Sendable {
    let maia = MaiaLoader()
    let stockfish = StockfishLoader()

    func release() async {
        await maia.release()
        await stockfish.release()
    }

    /// Whoever the game's record names.
    func opponent(for record: GameRecord) -> any Opponent {
        guard let computer = record.computer, !computer.isStockfish else { return StockfishPlayer(loader: stockfish) }
        return MaiaPlayer(loaders: self, setting: computer.setting, style: Style(rawValue: computer.style) ?? .natural,
                          opening: computer.opening?.compactMap { Move(uci: $0) } ?? [])
    }
}

/// Stockfish decides for every opponent about draws and resigning.
protocol JudgedOpponent: Opponent {
    var judge: StockfishLoader { get }
}

extension JudgedOpponent {
    /// You offer on your turn, so the computer is the other side.
    func acceptsDraw(in game: Game) async throws -> Bool {
        try await judge.stockfish().acceptsDraw(in: game, for: game.position.sideToMove.opposite)
    }

    func resigns(in game: Game) async throws -> Bool {
        guard ResignCheck.isWorthAsking(game) else { return false }
        return try await judge.stockfish().resigns(in: game)
    }
}

/// The human-like opponent at the strength and in the style the game began with.
struct MaiaPlayer: JudgedOpponent {
    let loaders: EngineLoaders
    let setting: Int
    let style: Style
    let opening: [Move]
    var judge: StockfishLoader { loaders.stockfish }

    func reply(to request: ReplyRequest) async throws -> Reply {
        // Without Stockfish the tricky style plays like natural, and the game goes on.
        let stockfish = style == .tricky ? try? await loaders.stockfish.stockfish() : nil
        let computer = ComputerOpponent(maia: try await loaders.maia.maia(), stockfish: stockfish, setting: setting, style: style, opening: opening)
        let reply = try await computer.reply(id: request.id, log: request.log, game: request.game)
        return Reply(move: reply.move, likeliest: reply.likeliest)
    }
}

/// Stockfish at full strength.
struct StockfishPlayer: JudgedOpponent {
    let loader: StockfishLoader
    var judge: StockfishLoader { loader }

    func reply(to request: ReplyRequest) async throws -> Reply {
        let move = try await loader.stockfish().reply(in: request.game.position, remaining: request.remaining)
        return Reply(move: move, likeliest: 1)
    }
}
