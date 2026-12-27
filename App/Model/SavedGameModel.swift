import BoardUI
import ChessCore
import Foundation
import Observation
import Storage

/// One saved game on the board, to step through.
@MainActor
@Observable
final class SavedGameModel {
    nonisolated let id: String
    private(set) var record: GameRecord
    let replay: GameReplay
    /// The line it had in the list.
    private(set) var line: LibraryGame
    let board = BoardController()
    /// Half-moves on the board.
    private(set) var ply = 0

    init?(record: GameRecord, line: LibraryGame) {
        guard let replay = GameReplay(record) else { return nil }
        id = record.id
        self.record = record
        self.replay = replay
        self.line = line
        board.movers = []
        board.face(line.you ?? .white)
        look(at: replay.moves.count)
    }

    var count: Int { replay.moves.count }
    var shown: Game { replay.game(at: ply) }
    var position: Position { replay.positions[ply] }

    /// The move that led to what is shown, in words.
    var lastMove: String? {
        ply > 0 ? BoardWording.move(replay.moves[ply - 1], in: replay.positions[ply - 1]) : nil
    }

    func look(at place: Int) {
        let place = min(max(place, 0), count)
        ply = place
        board.follow(shown)
    }

    func step(_ moves: Int) { look(at: ply + moves) }

    func name(_ side: Side) -> String {
        if line.you == side, record.computer != nil { return String(localized: "You") }
        if record.computer != nil { return GameWording.opponent(record) }
        return LibraryWording.name(side == .white ? line.white : line.black)
    }

    func status(_ side: Side) -> String {
        let game = shown
        if game.outcome != nil { return StatusWording.status(for: side, in: game, lastMove: lastMove) }
        return side == game.position.sideToMove ? "" : lastMove ?? ""
    }

    /// Reads the game again, after your side was chosen.
    func refresh(_ database: GameDatabase) async {
        guard let record = try? await database.game(line.id),
              let line = try? await database.libraryGame(record.id) else { return }
        self.record = record
        self.line = line
    }
}
