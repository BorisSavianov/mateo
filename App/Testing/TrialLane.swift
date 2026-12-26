#if MATEO_TEST
import ChessCore
import Foundation

/// A game as the test screen passes it between the devices: its number and its moves.
struct TrialGame: Codable, Equatable, Sendable {
    var id: String
    var log: [String]

    static func new() -> TrialGame { TrialGame(id: UUID().uuidString, log: []) }

    /// The game on a board, if every move is allowed.
    var game: Game? {
        var game = Game()
        for text in log {
            guard let move = Move(uci: text), (try? game.play(move)) != nil else { return nil }
        }
        return game
    }
}

/// One game followed over one carrier: the link or iCloud.
struct TrialLane {
    /// The side this device moves when the run plays by itself. White also begins new games.
    let plays: Side
    private(set) var game: TrialGame

    init(plays: Side, game: TrialGame = .new()) {
        self.plays = plays
        self.game = game
    }

    /// Moves made on this device's board. True if the other device has to be told.
    mutating func made(_ log: [String]) -> Bool {
        guard log != game.log else { return false }
        game.log = log
        return true
    }

    /// The other device's version. True if ours changed. The longer version of the same game counts;
    /// where the two parted, or it's another game, `theirsWins` decides.
    mutating func receive(_ theirs: TrialGame, theirsWins: Bool) -> Bool {
        guard theirs != game, theirs.game != nil else { return false }
        let same = theirs.id == game.id
        if same && game.log.starts(with: theirs.log) { return false }
        guard (same && theirs.log.starts(with: game.log)) || theirsWins else { return false }
        game = theirs
        return true
    }

    /// True when this device's move ended the game. No answer will come, so white has to be asked again to
    /// begin the next one.
    var mustGoOn: Bool {
        guard plays == .white, let board = game.game, board.outcome != nil else { return false }
        return board.position.sideToMove != plays
    }

    /// Makes a random move if it's this device's turn. True if it did.
    mutating func moveByItself(using random: inout some RandomNumberGenerator) -> Bool {
        var board = game.game ?? Game()
        if board.outcome != nil {
            guard plays == .white else { return false }
            game = .new()
            board = Game()
        }
        guard board.position.sideToMove == plays, let move = board.position.legalMoves().randomElement(using: &random) else { return false }
        game.log.append(move.uci)
        return true
    }
}
#endif
