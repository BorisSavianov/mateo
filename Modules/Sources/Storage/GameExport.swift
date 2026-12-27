import ChessCore
import Foundation
import GRDB

/// A PGN file and how many games it holds.
public struct GameExport: Sendable {
    public let data: Data
    public let games: Int
}

extension GameDatabase {
    /// These games, or every game that isn't deleted, as one PGN file. Cancel the task to stop.
    @concurrent
    public func exportPGN(_ ids: [String]? = nil, progress: @Sendable (Double) -> Void = { _ in }) async throws -> GameExport {
        let all: [String]
        if let ids {
            all = ids
        } else {
            all = try await read { try String.fetchAll($0, sql: "select id from library where deleted is null order by begun, rowid") }
        }
        var data = Data(), count = 0
        for first in stride(from: 0, to: all.count, by: 200) {
            try Task.checkCancellation()
            let chunk = Array(all[first..<min(first + 200, all.count)])
            let bodies = try await read { db in
                try chunk.compactMap { try Data.fetchOne(db, sql: "select body from record where name = ?", arguments: ["game-" + $0]) }
            }
            for body in bodies {
                guard let game = (try? GameRecord(body))?.pgnGame else { continue }
                if count > 0 { data.append(0x0A) }
                data.append(contentsOf: game.pgn.utf8)
                count += 1
            }
            progress(Double(first + chunk.count) / Double(all.count))
        }
        progress(1)
        return GameExport(data: data, games: count)
    }
}

private extension PGNMove {
    /// The move and what branches off there, without any words.
    var bare: PGNMove { PGNMove(move, variations: variations.map { $0.map(\.bare) }) }
}

extension GameRecord {
    /// The current line, without takebacks, with what the game's file or clocks say about it.
    public var pgnGame: PGNGame? {
        guard let replay = GameReplay(self) else { return nil }
        let written = json["pgn"]?["text"]?.string.flatMap { PGN.moves(in: $0, from: replay.start) }
        var moves = written?.moves ?? []
        let same = zip(moves, replay.moves).prefix { $0.move == $1 }.count
        moves.removeSubrange(same...)
        moves += replay.moves.dropFirst(same).map { PGNMove($0) }
        let variations = Variations(self)
        for index in moves.indices {
            // A file's own comments inside its variations are kept only while nobody has changed the lines there.
            let lines = variations.written(after: replay.moves.prefix(index).map { $0 })
            if lines.map({ $0.map(\.bare) }) != moves[index].variations.map({ $0.map(\.bare) }) { moves[index].variations = lines }
        }
        for (index, clock) in replay.clocks.enumerated() where clock != nil { moves[index].clock = clock }

        var tags = json["pgn"]?["tags"]?.array?.compactMap { tag -> PGNTag? in
            guard let pair = tag.array, pair.count == 2, let name = pair[0].string, let value = pair[1].string else { return nil }
            return PGNTag(name, value)
        } ?? ownTags
        tags.removeAll { $0.name == "RecordId" }
        tags.append(PGNTag("RecordId", id))
        return PGNGame(tags: tags, start: replay.start == .start ? nil : replay.start, comment: written?.comment, moves: moves,
                       outcome: replay.outcome)
    }

    /// The tags of a game that didn't come from a file.
    private var ownTags: [PGNTag] {
        var tags = [PGNTag("White", GameDatabase.name(self, "white")), PGNTag("Black", GameDatabase.name(self, "black"))]
        if let begun, begun.count >= 10 {
            tags.append(PGNTag("Date", String(begun.prefix(10)).replacing("-", with: ".")))
            if begun.count >= 19 { tags.append(PGNTag("Time", String(begun.dropFirst(11).prefix(8)))) }
        }
        if let clock { tags.append(PGNTag("TimeControl", clock)) }
        return tags
    }
}
