import ChessCore
import Foundation
import GRDB

/// What the link keeps: its games, between your devices or with a friend, and which game between your devices is open.
extension GameDatabase {
    /// Saves a game between your devices as the link has it. Unlike `savePlay`, it may replace moves this
    /// device had and the Mac never got. Notes stay as they are here.
    public func saveLinked(_ game: GameRecord) async throws {
        guard game.kind == .devices || game.kind == .friend else { return }
        try await write { db, stamp in
            var record = game
            if let old = try Self.game(game.id, db) {
                // Nothing of a game that was deleted for good comes back.
                guard old.kind == game.kind, !old.isEmptied else { return }
                guard old.log != game.log || old.left != game.left || old.now != game.now else { return }
                record = old
                for key in ["log", "left", "now"] { record.set(key, game.json[key] ?? .null) }
                // Deleted on the other device while it was open here: playing on keeps it.
                if record.isDeleted, record.events.count > old.events.count {
                    record.set("played", stamp.json)
                    return try Self.save(Self.marked(record, false, stamp), db, gone: .some(nil))
                }
            }
            record.set("played", stamp.json)
            try Self.save(record, db)
        }
    }

    /// Removes a game between your devices that turned out to have no move.
    public func removeLinked(_ id: String) async throws {
        try await write { db, _ in
            let kind = try Self.game(id, db)?.kind
            guard kind == .devices || kind == .friend else { return }
            try db.execute(sql: "delete from record where name = ?", arguments: ["game-" + id])
            try db.execute(sql: "delete from search where rowid = (select rowid from library where id = ?)", arguments: [id])
            try db.execute(sql: "delete from library where id = ?", arguments: [id])
        }
    }

    /// Every game between your devices, the last played first.
    public func linkedGames() async throws -> [GameRecord] {
        try await read { db in
            try Data.fetchAll(db, sql: """
                select body from record join library on record.name = 'game-' || library.id
                where library.kind = ? order by played desc
                """, arguments: [Self.kinds.firstIndex(of: .devices)]).compactMap { try? GameRecord($0) }
        }
    }

    /// Which game is open between your devices, and which invitations no longer count. This device's own.
    public func linkMemory() async throws -> Data? {
        try await read { try Self.local("link", $0)?.data }
    }

    public func keepLinkMemory(_ memory: Data) async throws {
        let value = try JSON(memory)
        try await write { db, _ in try Self.setLocal("link", value, db) }
    }
}
