import ChessCore
import Engines
import Foundation
import GameSession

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

/// The computer in a game: the human-like opponent at the strength the game began with.
struct MaiaPlayer: Opponent {
    let loader: MaiaLoader
    let setting: Int
    let opening: [Move]

    func reply(to request: ReplyRequest) async throws -> Reply {
        let computer = ComputerOpponent(maia: try await loader.maia(), setting: setting, opening: opening)
        let reply = try await computer.reply(id: request.id, log: request.log, game: request.game)
        return Reply(move: reply.move, likeliest: reply.likeliest)
    }
}
