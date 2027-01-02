import Foundation
import GRDB

public enum DatabaseProblem: Error, Equatable {
    /// A newer version of the app has opened this database. Nothing was changed.
    case newer
    /// The file can't be read as a database, or parts of it can't. See `setAside` and `useLastCopy`.
    case damaged
    /// The device has no room. What was saved before is still there.
    case full
    /// The file can't be opened now, for example before the first unlock after a restart. Try again later.
    case unavailable
    /// A new layout couldn't be set up. The database is as it was.
    case updateFailed
    /// The saved game is longer than, or different from, the one to be saved.
    case outdated
    case other(String)

    init(_ error: any Error) {
        if let problem = error as? DatabaseProblem { self = problem; return }
        guard let error = error as? DatabaseError else { self = .other("\(error)"); return }
        switch error.resultCode {
        case .SQLITE_FULL: self = .full
        case .SQLITE_NOTADB, .SQLITE_CORRUPT: self = .damaged
        case .SQLITE_CANTOPEN, .SQLITE_PERM, .SQLITE_AUTH, .SQLITE_READONLY, .SQLITE_IOERR, .SQLITE_BUSY: self = .unavailable
        default: self = .other(error.description)
        }
    }
}

/// One numbered change of the layout, run in its own transaction.
struct DatabaseStep: Sendable {
    let name: String
    let run: @Sendable (Database) throws -> Void
}

/// A line in a list of games.
public struct GameRow: Sendable, Equatable {
    public let id: String
    public let begun: String?
    public let white: String
    public let black: String
    public let halfMoves: Int
}

/// Your file: every game and setting, and the lists worked out from them (data reference, section 6).
/// A change is saved completely or not at all.
public final class GameDatabase: Sendable {
    static let fileName = "Games.sqlite"
    /// Goes up when the lists are worked out differently. They are then rebuilt from the records.
    static let derived = 2

    /// Keep it in the Keychain, on this device only, and give it to `open` the next time.
    public let deviceID: String
    let pool: any DatabaseWriter
    let clock: @Sendable () -> Date

    init(pool: any DatabaseWriter, deviceID: String, clock: @escaping @Sendable () -> Date) {
        self.pool = pool
        self.deviceID = deviceID
        self.clock = clock
    }

    // MARK: Opening

    /// Opens the database in that folder, or makes it. If the kept device ID isn't the one inside, the file came
    /// from another device's backup, and this device gets an ID of its own. Without a Keychain that can't be
    /// told, and the one inside counts.
    public static func open(in folder: URL, keptDeviceID: String?, hasKeychain: Bool = true) async throws -> GameDatabase {
        try await open(in: folder, keptDeviceID: keptDeviceID, hasKeychain: hasKeychain, steps: steps, clock: { Date() })
    }

    static func open(in folder: URL, keptDeviceID: String?, hasKeychain: Bool = true, steps: [DatabaseStep] = steps,
                     clock: @escaping @Sendable () -> Date = { Date() }) async throws -> GameDatabase {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var migrator = DatabaseMigrator()
            for step in steps { migrator.registerMigration(step.name) { try step.run($0) } }
            let path = folder.appending(path: fileName).path
            if try isNewer(path, than: migrator) { throw DatabaseProblem.newer }
            var configuration = Configuration()
            configuration.label = "Games"
            let pool = try DatabasePool(path: path, configuration: configuration)
            try await update(pool, in: folder, with: migrator)
            let id = try await pool.write { db in
                let inside = try local("device", db)?.string
                let id = inside != nil && (inside == keptDeviceID || !hasKeychain) ? inside! : newDeviceID()
                if id != inside { try setLocal("device", .string(id), db) }
                if try local("derived", db) != .int(derived) { try rebuildLists(db) }
                return id
            }
            return GameDatabase(pool: pool, deviceID: id, clock: clock)
        } catch {
            throw DatabaseProblem(error)
        }
    }

    /// Looks without writing. Opening a pool already writes to the file.
    private static func isNewer(_ path: String, than migrator: DatabaseMigrator) throws -> Bool {
        guard FileManager.default.fileExists(atPath: path) else { return false }
        var configuration = Configuration()
        configuration.readonly = true
        // SQLite can't open the main file alone just for reading, as when a backup brought back nothing else. Without the
        // side file nothing waits there, so what the main file holds is all.
        let alone = !FileManager.default.fileExists(atPath: path + "-wal")
        let place = alone ? URL(filePath: path).absoluteString + "?immutable=1" : path
        return try DatabaseQueue(path: place, configuration: configuration).read { try migrator.hasBeenSuperseded($0) }
    }

    private static func update(_ pool: DatabasePool, in folder: URL, with migrator: DatabaseMigrator) async throws {
        let (done, last) = try await pool.read { db in
            (try migrator.hasCompletedMigrations(db), try migrator.completedMigrations(db).last)
        }
        if done { return }
        guard let last else { return try migrator.migrate(pool) }

        let files = FileManager.default, copy = folder.appending(path: "Games version \(last).sqlite")
        try await makeCopy(of: pool, at: copy, in: folder)
        do {
            try migrator.migrate(pool)
        } catch {
            try pool.close()
            try replace(with: copy, in: folder)
            // The next try makes a new copy. An older app may have played on by then.
            try files.removeItem(at: copy)
            throw DatabaseProblem.updateFailed
        }
    }

    private static func makeCopy(of pool: DatabasePool, at copy: URL, in folder: URL) async throws {
        let files = FileManager.default
        guard !files.fileExists(atPath: copy.path) else { return }
        let half = folder.appending(path: "copy.tmp")
        if files.fileExists(atPath: half.path) { try files.removeItem(at: half) }
        try await pool.writeWithoutTransaction { try $0.execute(sql: "vacuum into ?", arguments: [half.path]) }
        let older = copies(in: folder)
        try files.moveItem(at: half, to: copy)
        for old in older { try? files.removeItem(at: old) }
    }

    /// Puts a copy where the database is. The copy itself stays.
    private static func replace(with copy: URL, in folder: URL) throws {
        let files = FileManager.default, half = folder.appending(path: "copy.tmp")
        if files.fileExists(atPath: half.path) { try files.removeItem(at: half) }
        try files.copyItem(at: copy, to: half)
        for ending in ["", "-wal", "-shm"] {
            let part = folder.appending(path: fileName + ending)
            if files.fileExists(atPath: part.path) { try files.removeItem(at: part) }
        }
        try files.moveItem(at: half, to: folder.appending(path: fileName))
    }

    private static func copies(in folder: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("Games version ") && $0.pathExtension == "sqlite" }
    }

    // MARK: A damaged file

    /// The copy made before the last change of layout, or nil.
    public static func lastCopy(in folder: URL) -> URL? {
        copies(in: folder).max { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Moves the damaged file into a folder of its own, which is returned. Nothing is deleted.
    public static func setAside(in folder: URL) throws -> URL {
        let files = FileManager.default
        let aside = folder.appending(path: "Damaged \(Int(Date().timeIntervalSince1970 * 1000))")
        try files.createDirectory(at: aside, withIntermediateDirectories: false)
        for ending in ["", "-wal", "-shm"] where files.fileExists(atPath: folder.appending(path: fileName + ending).path) {
            try files.moveItem(at: folder.appending(path: fileName + ending), to: aside.appending(path: fileName + ending))
        }
        return aside
    }

    /// Starts again from the last copy, once the damaged file is set aside.
    public static func useLastCopy(in folder: URL) throws {
        guard let copy = lastCopy(in: folder), !FileManager.default.fileExists(atPath: folder.appending(path: fileName).path)
        else { throw DatabaseProblem.unavailable }
        try replace(with: copy, in: folder)
    }

    // MARK: Games

    /// Saves a game after a move, a takeback, its end, or when its clocks stop. `game` says what the game is; it's
    /// written with the first move. A saved game only ever gets longer.
    public func savePlay(of game: GameRecord, log: String, left: [Int?], now: [Int]?, aids: [Int] = []) async throws {
        let events = log.split(separator: " ")
        guard !events.isEmpty else { return }
        try await write { db, stamp in
            var record = try Self.game(game.id, db) ?? game
            guard events.starts(with: record.events), !record.isEmptied else { throw DatabaseProblem.outdated }
            record.set("log", .string(log))
            record.set("left", .array(left.map { $0.map(JSON.int) ?? .null }))
            record.set("now", now.map { .array($0.map(JSON.int)) } ?? .null)
            if !aids.isEmpty { record.set("aids", .array(Set(record.aids + aids).sorted().map(JSON.int))) }
            record.set("played", stamp.json)
            // Deleted on the other device while it was open here: playing on keeps it.
            if record.isDeleted, events.count > (try Self.game(game.id, db)?.events.count ?? 0) {
                return try Self.save(Self.marked(record, false, stamp), db, gone: .some(nil))
            }
            try Self.save(record, db)
        }
    }

    public func game(_ id: String) async throws -> GameRecord? { try await read { try Self.game(id, $0) } }

    /// Games without a result, the last played first.
    public func unfinished() async throws -> [GameRow] {
        try await read { db in
            try Row.fetchAll(db, sql: """
                select id, begun, white, black, moves from library
                where finished = 0 and deleted is null order by played desc
                """).map { GameRow(id: $0["id"], begun: $0["begun"], white: $0["white"], black: $0["black"], halfMoves: $0["moves"]) }
        }
    }

    /// The records behind `unfinished`, in the same order. One that can't be read is left out.
    public func unfinishedGames() async throws -> [GameRecord] {
        try await read { db in
            try Data.fetchAll(db, sql: """
                select body from record join library on record.name = 'game-' || library.id
                where finished = 0 and deleted is null order by played desc
                """).compactMap { try? GameRecord($0) }
        }
    }

    /// Puts a game into Recently Deleted, or brings it back.
    public func setDeleted(_ id: String, _ deleted: Bool) async throws {
        try await write { db, stamp in
            guard let record = try Self.game(id, db), !record.isEmptied, record.isDeleted != deleted else { return }
            try Self.save(Self.marked(record, deleted, stamp), db, gone: .some(deleted ? self.clock() : nil))
        }
    }

    /// A new game with the same choices. If the old one has no result, it goes to Recently Deleted.
    public func startAgain(_ id: String, newID: String = GameRecord.newID(), begun: Date) async throws -> GameRecord? {
        try await write { db, stamp in
            guard let old = try Self.game(id, db), let next = old.again(id: newID, begun: begun) else { return nil }
            if !old.isFinished, !old.isDeleted { try Self.save(Self.marked(old, true, stamp), db, gone: .some(self.clock())) }
            return next
        }
    }

    static func marked(_ record: GameRecord, _ deleted: Bool, _ stamp: Stamp) -> GameRecord {
        var record = record
        record.set("del", .object(["on": .bool(deleted), "at": stamp.json, "seen": deleted ? .string(record.seen) : .null]))
        return record
    }

    static func game(_ id: String, _ db: Database) throws -> GameRecord? {
        try Data.fetchOne(db, sql: "select body from record where name = ?", arguments: ["game-" + id]).map { try GameRecord($0) }
    }

    /// Writes the record and everything worked out from it. `gone` changes only with a deletion.
    static func save(_ record: GameRecord, _ db: Database, gone: Date?? = .none) throws {
        try put("game-" + record.id, kind: 1, record.json, db)
        if case .some(let date) = gone {
            try db.execute(sql: "update record set gone = ? where name = ?", arguments: [date?.timeIntervalSince1970, "game-" + record.id])
        }
        try list(record, db)
    }

    static func put(_ name: String, kind: Int, _ json: JSON, _ db: Database) throws {
        try db.execute(sql: """
            insert into record (name, kind, body, unsent, edit) values (?, ?, ?, 1, 1)
            on conflict (name) do update set body = excluded.body, unsent = 1, edit = edit + 1
            """, arguments: [name, kind, json.data])
    }

    // MARK: Settings

    /// A setting that syncs, or nil if it was never changed.
    public func setting(_ key: String) async throws -> JSON? {
        try await read { try Self.settings($0)["e"]?[key]?.array?.first }
    }

    public func set(_ key: String, _ value: JSON) async throws {
        try await write { db, stamp in
            guard case .object(var all) = try Self.settings(db) else { return }
            var entries: [String: JSON] = [:]
            if case .object(let kept)? = all["e"] { entries = kept }
            entries[key] = .array([value, stamp.json])
            all["e"] = .object(entries)
            try Self.put("settings", kind: 3, .object(all), db)
        }
    }

    /// Something that stays on this device, such as sound or haptics.
    public func local(_ key: String) async throws -> JSON? { try await read { try Self.local(key, $0) } }
    public func setLocal(_ key: String, _ value: JSON) async throws { try await write { db, _ in try Self.setLocal(key, value, db) } }

    static func settings(_ db: Database) throws -> JSON {
        try Data.fetchOne(db, sql: "select body from record where name = 'settings'").map { try JSON($0) }
            ?? .object(["v": .int(1), "e": .object([:])])
    }

    static func local(_ key: String, _ db: Database) throws -> JSON? {
        try Data.fetchOne(db, sql: "select value from state where key = ?", arguments: [key]).map { try JSON($0) }
    }

    static func setLocal(_ key: String, _ value: JSON, _ db: Database) throws {
        try db.execute(sql: "insert into state (key, value) values (?, ?) on conflict (key) do update set value = excluded.value",
                       arguments: [key, value.data])
    }

    /// Eight characters from a to z and 2 to 7.
    private static func newDeviceID() -> String { String((0..<8).map { _ in "abcdefghijklmnopqrstuvwxyz234567".randomElement()! }) }

    // MARK: Transactions

    func read<T: Sendable>(_ body: @escaping @Sendable (Database) throws -> T) async throws -> T {
        do { return try await pool.read(body) } catch { throw DatabaseProblem(error) }
    }

    /// One transaction with a stamp of its own, later than every one before, whatever the device's clock says.
    func write<T: Sendable>(_ body: @escaping @Sendable (Database, Stamp) throws -> T) async throws -> T {
        do {
            return try await pool.write { [clock, deviceID] db in
                let last = try Self.local("stamp", db)?.int ?? 0
                let time = max(Int((clock().timeIntervalSince1970 * 1000).rounded(.down)), last + 1)
                try Self.setLocal("stamp", .int(time), db)
                return try body(db, Stamp(milliseconds: time, device: deviceID))
            }
        } catch {
            throw DatabaseProblem(error)
        }
    }

    // MARK: Lists

    static func rebuildLists(_ db: Database) throws {
        try db.execute(sql: "delete from library; delete from search; delete from own")
        let bodies = try Data.fetchCursor(db, sql: "select body from record where kind = 1 and body is not null")
        while let body = try bodies.next() {
            // A record that can't be read is left alone.
            if let record = try? GameRecord(body) { try list(record, db) }
        }
        try rebuildDays(db)
        try setLocal("derived", .int(derived), db)
    }

    static let results = ["1-0", "0-1", "1/2-1/2"]
    static let reasons = ["checkmate", "resignation", "time", "stalemate", "repetition", "fifty", "material", "time-material", "agreement", "other"]
    static let kinds: [GameRecord.Kind] = [.computer, .devices, .imported, .board, .friend]

    static func list(_ game: GameRecord, _ db: Database) throws {
        // The opening name is filled in separately (`nameOpenings`), and stays while the moves do.
        let opening = try String.fetchOne(db, sql: "select opening from library where id = ? and moves = ?",
                                          arguments: [game.id, game.halfMoves])
        // A line of `search` has the row number of its line in `library`, so that it's found at once.
        try db.execute(sql: "delete from search where rowid = (select rowid from library where id = ?)", arguments: [game.id])
        try db.execute(sql: "delete from library where id = ?", arguments: [game.id])
        try db.execute(sql: "delete from own where game = ?", arguments: [game.id])
        guard !game.isEmptied else { return }
        let end = game.end, played = Double(game.played.milliseconds) / 1000, white = name(game, "white"), black = name(game, "black")
        let result = end.flatMap { results.firstIndex(of: $0.result) }, you = try side(of: game, db)
        let person = game.computer.flatMap { $0.isStockfish ? nil : $0 }
        let counted = game.kind == .computer && end != nil && game.start == nil && !game.hasTakeback && !game.hasAids
            && !game.isDeleted && game.computer?.engine.hasPrefix("maia3") == true
        try db.execute(sql: """
            insert into library (id, of, kind, begun, played, ended, finished, deleted, result, how, white, black, you,
                                 setting, style, label, counted, moves, opening)
            values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, arguments: [
                game.id, game.json["of"]?.string, game.kind.flatMap(kinds.firstIndex(of:)), game.begun, played, end == nil ? nil : played,
                game.isFinished, game.isDeleted ? Stamp(game.json["del"]?["at"]).map { Double($0.milliseconds) / 1000 } : nil,
                result, end.flatMap { reasons.firstIndex(of: $0.reason) }, white, black, you.map { $0 == .white ? 0 : 1 },
                person?.setting, person?.style, person?.label, counted, game.halfMoves, opening,
            ])
        try db.execute(sql: "insert or replace into search (rowid, id, words) values (?, ?, ?)",
                       arguments: [db.lastInsertedRowID, game.id,
                                   words(of: game, white: white, black: black, result: result, you: you, opening: opening)])
        try Self.list(reviewOf: game, db)
    }

    static func name(_ game: GameRecord, _ side: String) -> String {
        let player = game.json[side]
        if let name = player?["name"]?.string { return name }
        if let computer = ComputerPlayer(player) { return computer.isStockfish ? "Stockfish" : "Computer (about \(computer.label))" }
        if let device = player?["device"]?.string { return device == "mac" ? "Mac" : "iPhone" }
        if player?["friend"] != nil { return game.you == (side == "white" ? .white : .black) ? "You" : "Your friend" }
        return "You"
    }

    // MARK: Layout

    /// Never change a step that a released version had. Add a new one.
    static let steps = [
        DatabaseStep(name: "1") { db in
            try db.execute(sql: """
                create table record (
                  name text primary key, kind integer not null, body blob, unsent integer not null, edit integer not null,
                  gone real, apple blob, held blob
                );
                create index record_unsent on record(kind) where unsent = 1;
                create index record_gone on record(gone) where gone is not null;
                create table state (key text primary key, value blob);
                create table library (
                  id text primary key, of text, kind integer, begun text, played real, ended real, finished integer,
                  deleted real, result integer, how integer, white text, black text, you integer,
                  setting integer, style text, label integer, counted integer, moves integer, opening text,
                  accuracyWhite real, accuracyBlack real, graph blob
                );
                create index library_list on library(finished, begun desc) where deleted is null;
                create index library_counted on library(ended) where counted = 1 and deleted is null;
                create table own (
                  id text primary key, game text, at integer, win integer, fen text, moves text, begun text
                );
                create index own_game on own(game);
                create table entry (
                  id text primary key, kind integer, at real, device text, day text,
                  puzzle text, rating integer, deviation integer, solved integer, wrong text, ms integer, how integer
                );
                create index entry_puzzle on entry(puzzle, at) where kind = 1;
                create index entry_at on entry(kind, at, device);
                create virtual table search using fts5(id unindexed, words);
                """)
        },
    ]
}
