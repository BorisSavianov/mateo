import Foundation
import GRDB

/// One record as iCloud has it: its contents and Apple's part, without which a save is refused.
public struct CloudRecordData: Sendable, Equatable {
    public var item: CloudItem
    public var system: Data?

    public init(item: CloudItem, system: Data?) {
        self.item = item
        self.system = system
    }
}

/// What receiving changed, for whatever is on the screen.
public enum CloudChange: Sendable, Equatable {
    /// A game is new or different. `grew` means that it has moves it didn't have.
    case game(String, grew: Bool, deleted: Bool)
    /// Both devices played on. The game keeps iCloud's moves, and ours are now the game `id`.
    case secondVersion(of: String, id: String)
    case settings
    case day
}

/// Records that are left alone, because this app can't read them.
public struct HeldCounts: Sendable, Equatable {
    /// Games written by a newer version of the app.
    public var newer = 0
    public var unreadable = 0

    public init(newer: Int = 0, unreadable: Int = 0) {
        self.newer = newer
        self.unreadable = unreadable
    }
}

/// What sync remembers on this device only.
enum CloudKey: String {
    /// Apple's engine's own state, and how far we have read iCloud's changes ourselves.
    case sync, bookmark
    case account
    /// Set once this device has seen the zone, and while its data is gone from iCloud.
    case zone, emptied
    /// The iCloud switch. Missing means on.
    case off
    /// Since when saves have failed for a reason nobody can name.
    case failing
}

/// A record to send, as it was when it was taken.
struct Outgoing: Sendable, Equatable {
    let item: CloudItem
    let edit: Int
    let system: Data?
}

private let thirtyDays: TimeInterval = 30 * 86400

/// The database's side of sync (data reference, sections 6 and 9). Every change is one transaction.
extension GameDatabase {
    static func inMemory(deviceID: String, clock: @escaping @Sendable () -> Date) throws -> GameDatabase {
        let queue = try DatabaseQueue()
        var migrator = DatabaseMigrator()
        for step in steps { migrator.registerMigration(step.name) { try step.run($0) } }
        try migrator.migrate(queue)
        try queue.write { try setLocal("device", .string(deviceID), $0) }
        return GameDatabase(pool: queue, deviceID: deviceID, clock: clock)
    }

    // MARK: Changes of your own

    /// Saves what was played even if the game has moved on meanwhile, and says where it is now. If the other
    /// device's moves arrived while ours were on the board, ours become the second version.
    public func keepPlaying(_ game: GameRecord, log: String, left: [Int?], now: [Int]?) async throws -> String {
        try await write { db, stamp in
            guard let stored = try Self.game(game.id, db), !stored.isEmptied else {
                throw DatabaseProblem.outdated
            }
            let events = log.split(separator: " ")
            if stored.events.starts(with: events), stored.events.count > events.count { return game.id }
            var mine = stored
            mine.set("log", .string(log))
            mine.set("left", .array(left.map { $0.map(JSON.int) ?? .null }))
            mine.set("now", now.map { .array($0.map(JSON.int)) } ?? .null)
            mine.set("played", stamp.json)
            if events.starts(with: stored.events) {
                try Self.save(mine, db)
                return game.id
            }
            guard let second = Merge.game(mine.json, stored.json).second, let id = second["id"]?.string else { return game.id }
            var changes: [CloudChange] = []
            try self.place(second, db, &changes)
            return id
        }
    }

    /// One entry of the notes: a variation you added or removed, or which side was you.
    func setNote(_ id: String, _ key: String, _ value: JSON) async throws {
        try await change(id) { record, stamp in
            var notes: [String: JSON] = [:]
            if case .object(let kept)? = record.json["notes"] { notes = kept }
            notes[key] = .array([value, stamp.json])
            record.set("notes", .object(notes))
        }
    }

    /// Changes a saved game in one transaction.
    func change(_ id: String, _ body: @escaping @Sendable (inout GameRecord, Stamp) -> Void) async throws {
        try await write { db, stamp in
            guard var record = try Self.game(id, db), !record.isEmptied else { return }
            body(&record, stamp)
            try self.store("game-" + id, record.json, unsent: true, db)
        }
    }

    /// An entry of today's day record: a puzzle attempt, the chosen rating or your rating elsewhere.
    public func addPractice(_ value: JSON, id: String = String(GameRecord.newID().prefix(12)), at date: Date) async throws {
        let (suffix, day) = Self.day(date)
        try await write { [deviceID] db, stamp in
            let name = "day-\(deviceID)-\(suffix)"
            var all: [String: JSON] = ["v": .int(1), "device": .string(deviceID), "day": .string(day), "e": .object([:])]
            if case .object(let kept)? = try Self.body(name, db) { all = kept }
            var entries: [String: JSON] = [:]
            if case .object(let kept)? = all["e"] { entries = kept }
            entries[id] = .array([value, stamp.json])
            all["e"] = .object(entries)
            try self.store(name, .object(all), unsent: true, db)
        }
    }

    /// The local date, as `20261226` for the record's name and `2026-12-26` inside it.
    private static func day(_ date: Date) -> (String, String) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let (year, month, day) = (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return (String(format: "%04d%02d%02d", year, month, day), String(format: "%04d-%02d-%02d", year, month, day))
    }

    // MARK: Sending

    /// What iCloud doesn't have, in the order to send it: settings, unfinished games, days, then finished
    /// games from the newest. A game still going on may wait a minute.
    func unsentNames() async throws -> [(name: String, waits: Bool)] {
        try await read { db in
            try Row.fetchAll(db, sql: """
                select name, ifnull(finished = 0 and deleted is null, 0) as waits,
                  case when record.kind = 3 then 0 when record.kind = 1 and finished = 0 and deleted is null then 1
                       when record.kind = 2 then 2 else 3 end as turn
                from record left join library on record.name = 'game-' || library.id
                where unsent = 1 and body is not null and held is null
                order by turn, begun desc, name
                """).map { (name: $0["name"], waits: $0["waits"]) }
        }
    }

    func outgoing(_ name: String) async throws -> Outgoing? {
        try await read { db in
            guard let row = try Row.fetchOne(db, sql: """
                select body, edit, apple from record where name = ? and unsent = 1 and body is not null and held is null
                """, arguments: [name]) else { return nil }
            let body: Data = row["body"]
            let v = (try? JSON(body))?["v"]?.int ?? 1
            return Outgoing(item: CloudItem(name: name, v: v, body: body), edit: row["edit"], system: row["apple"])
        }
    }

    /// iCloud has this version now. It stays unsent if it has changed since it was taken.
    func sent(_ item: CloudItem, edit: Int?, system: Data?) async throws {
        try await write { [clock] db, _ in
            guard let row = try Row.fetchOne(db, sql: "select body, edit from record where name = ?", arguments: [item.name]) else { return }
            let body: Data? = row["body"]
            let same = edit.map { $0 == row["edit"] } ?? (body == item.body)
            try db.execute(sql: "update record set apple = ?, unsent = case when ? then 0 else unsent end where name = ?",
                           arguments: [system, same, item.name])
            try Self.dropApplesPart(item.name, today: Self.day(clock()).0, db)
        }
    }

    /// Apple's part is needed while something is unsent or the record is likely to change again: the settings,
    /// today's day record and unfinished games.
    private static func dropApplesPart(_ name: String, today: String, _ db: Database) throws {
        if name == "settings" || (name.hasPrefix("day-") && name.hasSuffix(today)) { return }
        try db.execute(sql: """
            update record set apple = null where name = ? and unsent = 0 and held is null
              and not exists (select 1 from library where 'game-' || id = record.name and finished = 0)
            """, arguments: [name])
    }

    /// iCloud doesn't know this record any more. The next save makes it anew.
    func forgetApplesPart(of names: [String]) async throws {
        try await write { db, _ in
            for name in names { try db.execute(sql: "update record set apple = null where name = ?", arguments: [name]) }
        }
    }

    /// For "Upload Again" and for adding these games to another account.
    func uploadEverything() async throws {
        try await write { db, _ in
            try db.execute(sql: "update record set apple = null, unsent = 1, edit = edit + 1")
            try Self.clear([.sync, .bookmark, .zone, .emptied, .failing], db)
        }
    }

    // MARK: Receiving

    /// Takes in what arrived from iCloud, all of it in one transaction.
    @discardableResult
    func receive(_ records: [CloudRecordData], known: Int = GameRecord.format) async throws -> [CloudChange] {
        try await write { [clock] db, _ in
            var changes: [CloudChange] = []
            for record in records { try self.apply(record, known: known, replayed: false, today: Self.day(clock()).0, db, &changes) }
            return changes
        }
    }

    /// After an update: what was held is received again.
    @discardableResult
    func readHeld(known: Int = GameRecord.format) async throws -> [CloudChange] {
        try await write { [clock] db, _ in
            var changes: [CloudChange] = []
            for row in try Row.fetchAll(db, sql: "select name, held, apple from record where held is not null") {
                let data: Data = row["held"], name: String = row["name"]
                let record = CloudRecordData(item: CloudItem(name: name, body: data), system: row["apple"])
                guard Self.readable(record.item, known: known) != nil else { continue }
                try self.apply(record, known: known, replayed: true, today: Self.day(clock()).0, db, &changes)
            }
            return changes
        }
    }

    public func heldCounts(known: Int? = nil) async throws -> HeldCounts {
        let known = known ?? GameRecord.format
        return try await read { db in
            var counts = HeldCounts()
            for row in try Row.fetchAll(db, sql: "select kind, held from record where held is not null") {
                let data: Data = row["held"]
                if let v = (try? JSON(data))?["v"]?.int, v > known {
                    if row["kind"] == 1 { counts.newer += 1 }
                } else {
                    counts.unreadable += 1
                }
            }
            return counts
        }
    }

    private static func kind(_ name: String) -> Int {
        name.hasPrefix("game-") ? 1 : name.hasPrefix("day-") ? 2 : name == "settings" ? 3 : 0
    }

    /// The record's contents, if this app knows how to read them.
    private static func readable(_ item: CloudItem, known: Int) -> JSON? {
        guard item.v <= known, let json = try? JSON(item.body), let v = json["v"]?.int, v <= known else { return nil }
        switch kind(item.name) {
        case 1: return (try? GameRecord(json))?.id == String(item.name.dropFirst(5)) ? json : nil
        case 2, 3: if case .object? = json["e"] { return json } else { return nil }
        default: return nil
        }
    }

    private func apply(_ record: CloudRecordData, known: Int, replayed: Bool, today: String, _ db: Database,
                       _ changes: inout [CloudChange]) throws {
        let name = record.item.name, kind = Self.kind(name)
        let row = try Row.fetchOne(db, sql: "select body, unsent from record where name = ?", arguments: [name])
        let data: Data? = row?["body"], unsent: Bool = row?["unsent"] ?? false
        try Self.raiseStamp(to: record.item.body, db)

        // A record of ours that can't be read is left alone too: nothing is written over it, and it isn't sent.
        let ours = data.flatMap { Self.readable(CloudItem(name: name, body: $0), known: known) }
        guard let theirs = Self.readable(record.item, known: known), data == nil || ours != nil else {
            try db.execute(sql: """
                insert into record (name, kind, unsent, edit, held, apple) values (?, ?, 0, 0, ?, ?)
                on conflict (name) do update set held = excluded.held, apple = excluded.apple
                """, arguments: [name, kind, record.item.body, record.system])
            return
        }
        try db.execute(sql: "update record set held = null where name = ?", arguments: [name])

        var result = theirs, second: JSON?
        // Nothing of ours is waiting and theirs was emptied: take it. But never over a game that was brought
        // back after that deletion, which only an outdated copy could ask for.
        let emptied = theirs["gone"]?.bool == true && !unsent
            && (ours.map { Self.deletedAt($0) <= Self.deletedAt(theirs) } ?? true)
        if let ours, !emptied {
            if kind == 1 { (result, second) = Merge.game(ours, theirs) } else { result = Merge.table(ours, theirs) }
        }
        // A version that was held may be gone from iCloud by now, so what waited to be sent still waits.
        let differs = result.fingerprint != theirs.fingerprint || (replayed && unsent)
        try store(name, result, unsent: differs, db, old: ours)
        try db.execute(sql: "update record set apple = ? where name = ?", arguments: [record.system, name])
        try Self.dropApplesPart(name, today: today, db)
        if result != ours { changes.append(Self.changed(name, from: ours, to: result)) }
        if let second { try place(second, db, &changes) }
    }

    /// Puts a second version where it belongs. If a game with its ID exists, the two are merged, which may
    /// give yet another one.
    private func place(_ second: JSON, _ db: Database, _ changes: inout [CloudChange]) throws {
        guard let id = second["id"]?.string, let original = second["of"]?.string else { return }
        let name = "game-" + id
        var result = second, more: JSON?
        let existing = try Self.body(name, db)
        if let existing {
            (result, more) = Merge.game(second, existing)
            if result == existing, more == nil { return }
        }
        if result != existing {
            try store(name, result, unsent: true, db, old: existing)
            changes.append(.secondVersion(of: original, id: id))
        }
        if let more { try place(more, db, &changes) }
    }

    private static func changed(_ name: String, from old: JSON?, to new: JSON) -> CloudChange {
        guard name.hasPrefix("game-") else { return name == "settings" ? .settings : .day }
        let moves = { (json: JSON?) in json?["log"]?.string?.split(separator: " ").count ?? 0 }
        return .game(String(name.dropFirst(5)), grew: moves(new) > moves(old),
                     deleted: new["gone"]?.bool == true || new["del"]?["on"]?.bool == true)
    }

    private static func deletedAt(_ game: JSON) -> Stamp { Stamp(game["del"]?["at"]) ?? .never }

    static func body(_ name: String, _ db: Database) throws -> JSON? {
        try Data.fetchOne(db, sql: "select body from record where name = ?", arguments: [name]).map { try JSON($0) }
    }

    /// Writes a record and everything worked out from it. `gone` is when this device first saw the game's
    /// present deletion, by its own clock.
    func store(_ name: String, _ json: JSON, unsent: Bool, _ db: Database, old: JSON? = nil) throws {
        let kind = Self.kind(name), before = try old ?? Self.body(name, db)
        try db.execute(sql: """
            insert into record (name, kind, body, unsent, edit) values (?, ?, ?, ?, 1)
            on conflict (name) do update set unsent = excluded.unsent,
              edit = edit + (body is not excluded.body), body = excluded.body
            """, arguments: [name, kind, json.data, unsent])
        guard kind == 1, let game = try? GameRecord(json) else { return }
        if game.isEmptied || !game.isDeleted {
            try db.execute(sql: "update record set gone = null where name = ?", arguments: [name])
        } else if before?["del"]?["at"] != json["del"]?["at"] {
            try db.execute(sql: "update record set gone = ? where name = ?", arguments: [clock().timeIntervalSince1970, name])
        } else {
            try db.execute(sql: "update record set gone = ifnull(gone, ?) where name = ?", arguments: [clock().timeIntervalSince1970, name])
        }
        try Self.list(game, db)
    }

    /// The device's last stamp rises to the highest one seen.
    private static func raiseStamp(to body: Data, _ db: Database) throws {
        guard let json = try? JSON(body) else { return }
        func highest(_ value: JSON) -> Int {
            switch value {
            case .array(let list):
                // A stamp is a time and a device ID, or nothing for the oldest.
                if list.count == 2, let time = list[0].int, let device = list[1].string, device.count == 8 || device.isEmpty,
                   time < 100_000_000_000_000 { return time }
                return list.reduce(0) { max($0, highest($1)) }
            case .object(let object): return object.values.reduce(0) { max($0, highest($1)) }
            default: return 0
            }
        }
        let seen = highest(json)
        if seen > (try local("stamp", db)?.int ?? 0) { try setLocal("stamp", .int(seen), db) }
    }

    // MARK: Emptying

    /// Removes the contents of games that have been deleted for thirty days. With iCloud on, only those it
    /// has. Emptying is a change like any other, so it is sent. `Syncer` does this; a build without iCloud
    /// calls it when it starts and once a day.
    public func empty(cloudOff: Bool) async throws {
        try await write { [clock] db, _ in
            let rows = try Row.fetchAll(db, sql: """
                select name, body from record where gone <= ? and held is null and (unsent = 0 or ?)
                """, arguments: [clock().timeIntervalSince1970 - thirtyDays, cloudOff])
            for row in rows {
                guard let game = try? GameRecord(row["body"] as Data), game.isDeleted, !game.isEmptied else { continue }
                var rest: [String: JSON] = ["gone": .bool(true), "id": .string(game.id)]
                for key in ["v", "of", "del"] { rest[key] = game.json[key] }
                try self.store(row["name"], .object(rest), unsent: true, db)
            }
        }
    }

    // MARK: What sync remembers

    func cloud(_ key: CloudKey) async throws -> Data? {
        try await read { try Data.fetchOne($0, sql: "select value from state where key = ?", arguments: [key.rawValue]) }
    }

    func setCloud(_ key: CloudKey, _ value: Data?) async throws {
        try await write { db, _ in
            guard let value else { return try Self.clear([key], db) }
            try db.execute(sql: "insert into state (key, value) values (?, ?) on conflict (key) do update set value = excluded.value",
                           arguments: [key.rawValue, value])
        }
    }

    private static func clear(_ keys: [CloudKey], _ db: Database) throws {
        for key in keys { try db.execute(sql: "delete from state where key = ?", arguments: [key.rawValue]) }
    }
}
