import ChessCore
import Foundation

/// Lets the test version start from a chosen position. The real app always starts a normal game.
enum TestHooks {
    static var startingGame: Game {
        #if MATEO_TEST
        // -position "<FEN>"
        if let fen = UserDefaults.standard.string(forKey: "position"), let position = try? Position(fen: fen) {
            return Game(start: position)
        }
        #endif
        return Game()
    }
}
