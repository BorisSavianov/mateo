import ChessCore
import Foundation

/// Lets the test version start from a chosen position. The real app always starts a normal game.
enum TestHooks {
    static var startingGame: Game {
        #if MATEO_TEST
        // -position "<FEN>" and -moves "e2e4 d7d5"
        return game(position: UserDefaults.standard.string(forKey: "position"),
                    moves: UserDefaults.standard.string(forKey: "moves"))
        #else
        return Game()
        #endif
    }

    #if MATEO_TEST
    static func game(position: String?, moves: String?) -> Game {
        var game = position.flatMap { try? Position(fen: $0) }.map { Game(start: $0) } ?? Game()
        for text in (moves ?? "").split(separator: " ") {
            guard let move = Move(uci: text), (try? game.play(move)) != nil else { break }
        }
        return game
    }
    #endif
}
