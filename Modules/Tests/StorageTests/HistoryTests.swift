import Foundation
import GRDB
@testable import Storage
import Testing

// The random histories of Phase 5 (docs/experiments/phase5/scripts4/sim.py), with the app's own code: two or
// three devices play, change, delete and review games, practise and change settings, while iCloud is slow,
// loses answers or is emptied, apps are closed and reinstalled, clocks are wrong and one device runs an older
// version. Afterwards all must hold the same, and nothing may be lost.
//
// MATEO_HISTORIES sets how many to run of each kind (100 if unset). Without it they run two at a time, so
// that tests with a time limit beside them aren't starved. MATEO_SEED runs one.

/// The same numbers for the same seed.
struct SeededNumbers: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private let day = 86_400.0

private struct Deletion {
    var game: String, log: [String], notes: JSON, at: Stamp, id: String, who: String, knew: Set<String>, entries: [String: Stamp]
}
private struct Write { var record: String, key: String, over: Stamp, value: Int, stamp: Stamp }

// One history touches its players one step at a time.
private final class Player: @unchecked Sendable {
    var name: String
    var database: GameDatabase
    var service: PretendService
    var syncer: Syncer
    let clock = FakeClock()
    var skew: Double
    var old: Bool
    var generation = 0
    var known: Int { old ? 1 : 2 }

    init(_ name: String, _ cloud: PretendCloud, skew: Double, old: Bool) throws {
        self.name = name
        self.skew = skew
        self.old = old
        database = try GameDatabase.inMemory(deviceID: name, clock: clock.now)
        service = PretendService(cloud)
        syncer = Syncer(database: database, service: service, known: old ? 1 : 2, now: clock.now)
    }

    /// The app is closed and opened again. Apple's list of what to send is gone with it.
    func restart() async {
        syncer = Syncer(database: database, service: service, known: known, now: clock.now)
        await syncer.start()
    }
}

/// How much a run really did, so that an empty run can't pass for a clean one.
private struct Tally: Sendable {
    var changes = 0, deletions = 0, seconds = 0, emptied = 0, held = 0, iCloudEmptied = 0, reinstalls = 0

    static func + (a: Tally, b: Tally) -> Tally {
        Tally(changes: a.changes + b.changes, deletions: a.deletions + b.deletions, seconds: a.seconds + b.seconds,
              emptied: a.emptied + b.emptied, held: a.held + b.held, iCloudEmptied: a.iCloudEmptied + b.iCloudEmptied,
              reinstalls: a.reinstalls + b.reinstalls)
    }
}

private final class History: @unchecked Sendable {
    let cloud = PretendCloud()
    var random: SeededNumbers
    var players: [Player] = []
    var now = 1_800_000_000.0
    var games = 0
    var reinstalled = false, wiped = false
    var tally = Tally()
    var fixed: Set<String> = []

    var plays: [(game: String, log: [String])] = []
    var made: [(game: String, who: String, seen: String)] = []
    var deletions: [Deletion] = []
    var backs: [(id: String, was: Stamp?, at: Stamp)] = []
    var hints: [(game: String, log: [String], at: Int)] = []
    var reviews: [(id: String, review: JSON)] = []
    var writes: [Write] = []
    var tops: Set<String> = []
    var practice: Set<String> = []
    var knew: [String: [String: Set<String>]] = [:]
    var emptied: [(key: String, at: Double, who: String)] = []
    /// Games that some device held emptied at some time, by the ID they began with.
    var everEmptied: Set<String> = []
    var deletedFirst: [String: Double] = [:]

    init(seed: UInt64) { random = SeededNumbers(state: seed) }

    func chance() -> Double { Double.random(in: 0..<1, using: &random) }
    func number(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &random) }
    func one<T>(_ list: [T]) -> T { list[number(0...list.count - 1)] }

    func setClocks() {
        for player in players { player.clock.set(now + player.skew) }
    }

    // MARK: Looking at a device

    func records(_ player: Player) async throws -> [String: JSON] {
        try await player.database.pool.read { db in
            var all: [String: JSON] = [:]
            for row in try Row.fetchAll(db, sql: "select name, body from record where body is not null") {
                all[row["name"]] = try JSON(row["body"] as Data)
            }
            return all
        }
    }

    func held(_ player: Player) async throws -> Set<String> {
        try await player.database.pool.read { try Set(String.fetchAll($0, sql: "select name from record where held is not null")) }
    }

    /// Games you could pick up: living or in Recently Deleted.
    func pickable(_ player: Player, deleted: Bool) async throws -> [JSON] {
        let held = try await held(player)
        return try await records(player).filter { name, body in
            name.hasPrefix("game-") && !held.contains(name) && body["gone"] == nil && (body["del"]?["on"]?.bool == true) == deleted
        }.sorted { $0.key < $1.key }.map(\.value)
    }

    func note(_ player: Player) async throws {
        for (name, body) in try await records(player) where name.hasPrefix("game-") {
            let first = body["of"]?.string ?? body["id"]!.string!
            if body["gone"] != nil { everEmptied.insert(first); continue }
            knew[player.name, default: [:]][first, default: []].insert(Merge.seen(body))
        }
    }

    // MARK: What people do

    private func put(_ player: Player, _ name: String, _ build: @escaping @Sendable (Stamp) -> JSON) async throws {
        try await player.database.write { [database = player.database] db, stamp in
            try database.store(name, build(stamp), unsent: true, db)
        }
    }

    private func entry(_ json: JSON?, _ key: String) -> Stamp { Stamp(json?[key]?.array?.last) ?? .never }

    func act(_ player: Player) async throws {
        let x = chance(), living = try await pickable(player, deleted: false)
        if x < 0.12 || living.isEmpty { return try await begin(player) }
        let game = one(living), id = game["id"]!.string!, first = game["of"]?.string ?? id
        let record = try GameRecord(game), log = record.events.map(String.init), over = record.end != nil
        if x < 0.5, !over {
            let y = chance()
            var next = log
            if y < 0.75 { next.append(one(["a", "b", "c", "d", "e", "f", "g", "h"])) }
            else if y < 0.9, log.count >= 2 { next.append("<2") }
            else { next.append(one(["1-0:resignation", "0-1:resignation", "1/2-1/2:agreement"])) }
            let text = next.joined(separator: " "), clocks = [number(0...9), number(0...9)]
            try await player.database.savePlay(of: record, log: text, left: Array(repeating: 1, count: next.count), now: clocks)
            plays.append((first, next))
            if chance() < 0.15 {
                let at = next.count
                try await player.database.change(id) { game, _ in
                    let aids = Set((game.json["aids"]?.array ?? []).compactMap(\.int) + [at])
                    game.set("aids", .array(aids.sorted().map(JSON.int)))
                }
                hints.append((first, next, at))
            }
        } else if x < 0.62 {
            try await write(player, id, one(["1", "2"]) + String(repeating: one(["x", "y", "z"]), count: number(1...2)), number(1...99))
        } else if x < 0.67 {
            let shown = notes(game).filter { $0.key != "you" && $0.value.array?.first?.int != 0 }.keys.sorted()
            guard !shown.isEmpty else { return }
            try await write(player, id, one(shown), 0)
        } else if x < 0.70, !player.old {
            // A key a later version adds, without a higher format. Only that version knows how to merge two
            // of them, so here it's set once and then only has to survive.
            try await player.database.change(id) { game, stamp in
                if game.json["extra"] == nil { game.set("extra", .array([.int(1), stamp.json])) }
            }
        } else if x < 0.72, !player.old {
            // Something an older version would misread, so the record asks for format 2.
            try await player.database.change(id) { game, _ in game.set("v", .int(2)) }
            try await write(player, id, "N" + one(["x", "y", "z"]), number(1...99))
        } else if x < 0.77 {
            try await player.database.setDeleted(id, true)
            guard let after = try await player.database.game(id), let at = Stamp(after.json["del"]?["at"]) else { return }
            deletedFirst["\(id) \(at.milliseconds) \(at.device)"] = now
            var entries: [String: Stamp] = [:]
            for key in notes(after.json).keys { entries[key] = entry(after.json["notes"], key) }
            deletions.append(Deletion(game: first, log: log, notes: after.json["notes"]!, at: at, id: id, who: player.name,
                                      knew: knew[player.name]?[first] ?? [], entries: entries))
        } else if x < 0.80 {
            let binned = try await pickable(player, deleted: true)
            guard !binned.isEmpty else { return }
            let game = one(binned), id = game["id"]!.string!
            try await player.database.setDeleted(id, false)
            guard let after = try await player.database.game(id), let at = Stamp(after.json["del"]?["at"]) else { return }
            backs.append((id, Stamp(game["del"]?["at"]), at))
        } else if x < 0.86 {
            guard over else { return }
            let review = JSON.object([
                "moves": .string(Merge.moves(game)), "engine": .string("stockfish-\(one([1, 1, 1, 2]))"),
                "size": .array([.int(one([1, 3])), .int(5)]), "scores": .array(Array(repeating: .null, count: number(1...9))),
            ])
            reviews.append((id, review))
            try await player.database.change(id) { game, _ in
                if let kept = game.json["review"], kept["moves"] == review["moves"], History.rank(kept) >= History.rank(review) { return }
                game.set("review", review)
            }
        } else if x < 0.93 {
            let id = String(format: "%010llx", random.next() >> 24)
            practice.insert(id)
            try await player.database.addPractice(.object(["t": .string("try")]), id: id, at: player.clock.now())
        } else {
            let key = one(["p", "q", "r"]), value = number(1...99)
            let before = try await records(player)["settings"]
            try await player.database.set(key, .int(value))
            let after = try await records(player)["settings"]
            writes.append(Write(record: "settings", key: key, over: entry(before?["e"], key), value: value, stamp: entry(after?["e"], key)))
            if !player.old, chance() < 0.1, case .object(var all)? = after {
                let name = "new" + one(["x", "y"])
                tops.insert(name)
                all[name] = .int(1)
                let whole = JSON.object(all)
                try await put(player, "settings") { _ in whole }
            }
        }
        guard x < 0.93 else { return }
        if let after = try await player.database.game(id) { made.append((first, player.name, after.seen)) }
    }

    /// A new game, or one imported from a file, which brings it back if it was deleted.
    private func begin(_ player: Player) async throws {
        let imported = chance() < 0.15
        let id: String, log: [String]
        if imported {
            let file = one(["1", "2"])
            id = "file" + file
            log = ["m" + file, "1-0:resignation"]
        } else {
            games += 1
            id = "g\(games)"
            log = [one(["a", "b", "c"])]
        }
        let name = "game-" + id
        if try await held(player).contains(name) { return }
        let existing = try await records(player)[name].flatMap { $0["gone"] == nil ? $0 : nil }
        if let existing, existing["del"]?["on"]?.bool != true { return }
        if imported {
            let was = existing.flatMap { Stamp($0["del"]?["at"]) }
            try await put(player, name) { stamp in
                var all: [String: JSON] = existing.flatMap { if case .object(let o) = $0 { o } else { nil } } ?? [
                    "v": .int(1), "id": .string(id), "of": .null, "kind": .string("import"), "log": .string(log.joined(separator: " ")),
                    "left": .array([.null, .null]), "now": .null, "aids": .array([]), "played": stamp.json, "notes": .object([:]),
                    "white": .object(["name": .string("Anna")]), "black": .object(["name": .string("Ben")]),
                ]
                all["del"] = .object(["on": .bool(false), "at": stamp.json, "seen": .null])
                return .object(all)
            }
            let after = try await player.database.game(id)!
            backs.append((id, was, Stamp(after.json["del"]?["at"])!))
            plays.append((id, after.events.map(String.init)))
        } else {
            try await player.database.savePlay(of: newGame(id), log: log[0], left: [1], now: [1, 1])
            plays.append((id, log))
        }
        made.append((id, player.name, try await player.database.game(id)!.seen))
    }

    private func notes(_ game: JSON) -> [String: JSON] {
        if case .object(let notes)? = game["notes"] { notes } else { [:] }
    }

    private func write(_ player: Player, _ id: String, _ key: String, _ value: Int) async throws {
        guard let before = try await player.database.game(id) else { return }
        try await player.database.setNote(id, key, .int(value))
        guard let after = try await player.database.game(id) else { return }
        writes.append(Write(record: id, key: key, over: entry(before.json["notes"], key), value: value, stamp: entry(after.json["notes"], key)))
    }

    static func rank(_ review: JSON) -> (Int, Int, Int, String) {
        let engine = Int(review["engine"]?.string?.split(separator: "-").last ?? "") ?? 0
        let size = review["size"]?.array?.compactMap(\.int) ?? [0, 0]
        return (engine * 100 + size[1], size[0], review["scores"]?.array?.count ?? 0, review.fingerprint)
    }

    // MARK: What the devices and iCloud do

    func chooseUploadAgain(_ player: Player) async {
        let emptied = await player.syncer.status == .emptied
        guard emptied || player.generation != cloud.generation else { return }
        player.generation = cloud.generation
        await player.syncer.uploadAgain()
    }

    func fetch(_ player: Player) async {
        await chooseUploadAgain(player)
        let interrupted = chance() < 0.2
        if chance() < 0.5 {
            await player.syncer.ask()
        } else {
            player.service.faults.interruptFetch = interrupted ? number(0...3) : nil
            await player.service.engine?.fetch()
            player.service.faults.interruptFetch = nil
            if interrupted { await player.restart() }
        }
    }

    func send(_ player: Player) async throws {
        await chooseUploadAgain(player)
        await player.syncer.pass(all: true)
        guard let engine = player.service.engine else { return }
        let lost = chance() < 0.15, edit = chance() < 0.3
        player.service.faults.loseAnswer = lost
        if edit {
            player.service.state.withLock { state in
                state.meanwhile = { [unowned self] in await self.unchecked { try await self.act(player) } }
            }
        }
        await engine.run(only: Array(engine.pending.shuffled(using: &random).prefix(number(1...6))))
        player.service.state.withLock { $0.meanwhile = nil }
        player.service.faults.loseAnswer = false
        if lost { await player.restart() }
    }

    private var trouble: (any Error)?
    private func unchecked(_ body: () async throws -> Void) async {
        do { try await body() } catch { trouble = error }
    }

    func emptyDeleted(_ player: Player) async throws {
        let before = try await records(player)
        try await player.database.empty(cloudOff: false)
        for (name, body) in try await records(player) where body["gone"] != nil && before[name]?["gone"] == nil {
            let at = Stamp(body["del"]?["at"])!
            emptied.append(("\(body["id"]!.string!) \(at.milliseconds) \(at.device)", now, player.name))
        }
    }

    func update(_ player: Player) async {
        guard player.old else { return }
        player.old = false
        await player.restart()
    }

    // MARK: A whole history

    func run(steps: Int, devices: Int) async throws -> [String] {
        let older = chance() < 0.5
        for index in 0..<devices {
            let skew = one([0, 0, 0, Double(number(-90_000...90_000)), one([0, 400 * day])])
            players.append(try Player(["aaaaaaaa", "bbbbbbbb", "cccccccc"][index], cloud, skew: skew, old: index == 0 && older))
        }
        setClocks()
        for player in players { await player.syncer.start() }
        for _ in 0..<steps {
            now += chance() < 0.5 ? one([5, 60, 3600, day, 20 * day]) : 30
            let player = one(players), x = chance()
            if chance() < 0.004 {
                player.skew = 0 // somebody puts the clock right
                fixed.insert(player.name)
            }
            setClocks()
            if x < 0.62 { try await act(player) }
            else if x < 0.78 { await fetch(player) }
            else if x < 0.93 { try await send(player) }
            else if x < 0.96 {
                try await emptyDeleted(player)
                await player.restart()
            } else if x < 0.97 { await update(player) }
            else if x < 0.98, !reinstalled, !wiped, try await clean(player), try await held(player).isEmpty {
                reinstalled = true
                try await reinstall(player)
            } else if x > 0.995, !wiped, !reinstalled {
                wiped = true
                cloud.deleteZone()
            }
            if let trouble { throw trouble }
            try await note(player)
            if try await !held(player).isEmpty { tally.held = 1 }
        }
        let bad = try await check()
        tally.changes = plays.count + writes.count
        tally.deletions = deletions.count
        tally.emptied = emptied.count
        tally.iCloudEmptied = wiped ? 1 : 0
        tally.reinstalls = reinstalled ? 1 : 0
        tally.seconds = try await records(players[0]).values.filter { $0["of"]?.string != nil }.count
        return bad
    }

    private func clean(_ player: Player) async throws -> Bool {
        try await player.database.pool.read { try Int.fetchOne($0, sql: "select count(*) from record where unsent = 1") } == 0
    }

    private func reinstall(_ player: Player) async throws {
        player.name = "dddddddd"
        player.database = try GameDatabase.inMemory(deviceID: player.name, clock: player.clock.now)
        player.service = PretendService(cloud)
        player.generation = cloud.generation
        await player.restart()
    }

    private func settle() async throws -> Bool {
        for _ in 0..<60 {
            for player in players {
                await chooseUploadAgain(player)
                await player.syncer.ask()
                await player.syncer.leaving()
            }
            var done = true
            for player in players {
                try await note(player)
                if try await !clean(player) { done = false }
                let read = PretendService.position(try await player.database.cloud(.bookmark))
                if read?.sequence != cloud.sequence, !cloud.records.isEmpty { done = false }
            }
            if done { return true }
        }
        return false
    }

    private func views() async throws -> [[String: String]] {
        var views: [[String: String]] = []
        for player in players { views.append(try await records(player).mapValues(\.fingerprint)) }
        return views
    }

    private func check() async throws -> [String] {
        var bad: Set<String> = []
        for player in players { await update(player) }
        if try await !settle() { bad.insert("never finished") }
        let views = try await views()
        if views.contains(where: { $0 != views[0] }) { bad.insert("devices differ") }
        for player in players where try await !held(player).isEmpty { bad.insert("still held") }
        let final = try await records(players[0])
        var families: [String: [JSON]] = [:]
        for (name, body) in final where name.hasPrefix("game-") {
            families[body["of"]?.string ?? body["id"]!.string!, default: []].append(body)
        }
        let events = { (game: JSON) in (game["log"]?.string ?? "").split(separator: " ").map(String.init) }
        let gone = { (game: JSON) in game["gone"] != nil }
        let on = { (game: JSON) in game["del"]?["on"]?.bool == true }

        // Every sequence of moves ever reached is still there, unless someone who had seen it deleted it.
        for play in plays {
            if !(families[play.game] ?? []).contains(where: { !gone($0) && events($0).starts(with: play.log) })
                && !deletions.contains(where: { $0.game == play.game && $0.log.starts(with: play.log) }) { bad.insert("moves lost") }
        }
        for (first, versions) in families {
            for game in versions where !gone(game) && on(game) {
                let theirs = deletions.filter { $0.game == first }
                let shown = notes(game).filter { $0.key != "you" && $0.value.array?.first?.int != 0 }
                if !theirs.contains(where: { $0.log.starts(with: events(game)) })
                    || shown.contains(where: { key, value in !theirs.contains { $0.notes[key] == value } }) { bad.insert("unseen work deleted") }
            }
            let living = versions.filter { !gone($0) && !on($0) }.map(events)
            // Each game is merged on its own, so two can end up alike in two cases, with nothing lost: a deleted
            // game was emptied before work on it arrived, or iCloud was emptied and filled again.
            if wiped || everEmptied.contains(first) { continue }
            for (i, a) in living.enumerated() where living.enumerated().contains(where: { i != $0 && $1.starts(with: a) }) {
                bad.insert("needless copy")
            }
        }

        // An entry someone knowingly replaced never returns, and the newest one is there.
        var entries: [String: [String: JSON]] = [:]
        for (name, body) in final {
            if name.hasPrefix("game-"), !gone(body) { entries[body["id"]!.string!] = notes(body) }
            if name == "settings", case .object(let e)? = body["e"] { entries["settings"] = e }
        }
        for write in writes {
            if deletions.contains(where: { $0.id == write.record && ($0.entries[write.key].map { $0 >= write.stamp } ?? false) }) { continue }
            guard let table = entries[write.record], write.record == "settings" || families[write.record]?.count == 1 else { continue }
            let have = table[write.key]
            if let have, Stamp(have.array?.last) == write.over, write.over != .never { bad.insert("older entry returned") }
            if have == nil || (Stamp(have?.array?.last) ?? .never) < write.stamp { bad.insert("entry lost") }
        }

        // A deletion holds unless someone else had worked on the game unseen, or it was brought back.
        for deletion in deletions {
            if made.contains(where: { $0.game == deletion.game && $0.who != deletion.who && !deletion.knew.contains($0.seen) }) { continue }
            for game in families[deletion.game] ?? [] where game["id"]?.string == deletion.id && !gone(game) {
                if events(game) == deletion.log && game["notes"] == deletion.notes && !on(game)
                    && !backs.contains(where: { $0.id == deletion.id && $0.at > deletion.at }) { bad.insert("deletion forgotten") }
            }
        }
        // Brought back on purpose: the same deletion doesn't take it away again.
        for back in backs {
            if final.values.contains(where: { $0["id"]?.string == back.id && on($0) && Stamp($0["del"]?["at"]) == back.was })
                && !deletions.contains(where: { $0.id == back.id && $0.at > back.at }) { bad.insert("deleted again") }
        }
        var found: Set<String> = []
        for (name, body) in final where name.hasPrefix("day-") {
            if case .object(let e)? = body["e"] { found.formUnion(e.keys) }
        }
        if found != practice { bad.insert("puzzle result lost") }
        if tops.contains(where: { final["settings"]?[$0] == nil }) { bad.insert("key of a later version lost") }
        // A hint marks every version of the game that has the move it was asked at, unless it went with a
        // version that was deleted and emptied.
        for hint in hints where families[hint.game]?.count == 1 {
            if everEmptied.contains(hint.game), deletions.contains(where: { $0.game == hint.game && $0.log.starts(with: hint.log) }) { continue }
            if families[hint.game]!.contains(where: { game in
                !gone(game) && events(game).starts(with: hint.log) && !(game["aids"]?.array ?? []).contains(.int(hint.at))
            }) { bad.insert("hint lost") }
        }
        // The best review ever made of exactly these moves is the one that's kept.
        for made in reviews {
            guard let game = final["game-" + made.id], !gone(game), .string(Merge.moves(game)) == made.review["moves"]!,
                  !deletions.contains(where: { $0.id == made.id }) else { continue }
            if game["review"].map({ History.rank($0) < History.rank(made.review) }) ?? true { bad.insert("review lost") }
        }
        if final.values.contains(where: { $0["review"] != nil && $0["review"]?["moves"]?.string != Merge.moves($0) }) {
            bad.insert("review of other moves")
        }
        if emptied.contains(where: { one in
            deletedFirst[one.key].map { one.at - $0 >= 0 && one.at - $0 < 28 * day } ?? false && !fixed.contains(one.who)
        }) { bad.insert("emptied too early") }

        // Six weeks later: deleted games are empty everywhere, also in iCloud, and nothing else has changed.
        now += 40 * day + 2 * 90_000
        setClocks()
        let keep = views[0].filter { name, _ in !(name.hasPrefix("game-") && final[name].map(on) == true) }
        for _ in 0..<8 {
            for player in players {
                try await player.database.empty(cloudOff: false)
                await player.syncer.ask()
                await player.syncer.leaving()
            }
        }
        // Deleted while the clock was ahead, and the clock was put right since: it waits until the clock is there
        // again. Late, never early.
        var waiting: Set<String> = []
        for player in players where fixed.contains(player.name) {
            waiting.formUnion(try await player.database.pool.read { [now] db in
                try String.fetchAll(db, sql: "select name from record where gone > ?", arguments: [now])
            })
        }
        for player in players {
            let all = try await records(player)
            if all.contains(where: { $0.key.hasPrefix("game-") && on($0.value) && !gone($0.value) && !waiting.contains($0.key) }) { bad.insert("deleted game never emptied") }
            if all.mapValues(\.fingerprint).filter({ keep[$0.key] != nil }) != keep { bad.insert("emptying changed something else") }
        }
        var inCloud: [String: JSON] = [:]
        for (name, item) in cloud.records { inCloud[name] = try JSON(item.body) }
        if inCloud.contains(where: { $1["gone"] == nil && $1["del"]?["on"]?.bool == true && !waiting.contains($0) }) { bad.insert("deleted game still in iCloud") }
        for player in players where try await records(player).mapValues(\.fingerprint) != inCloud.mapValues(\.fingerprint) {
            bad.insert("devices differ after emptying")
        }
        return bad.sorted()
    }
}

@Suite struct HistoryTests {
    static var environment: [String: String] { ProcessInfo.processInfo.environment }
    static var asked: Int? { environment["MATEO_HISTORIES"].flatMap { Int($0) } }
    static var count: Int { asked ?? 100 }

    private static func history(_ seed: UInt64, devices: Int) async throws -> (UInt64, [String], Tally) {
        let history = History(seed: seed &+ UInt64(devices) << 32)
        let bad = try await history.run(steps: 60, devices: devices)
        return (seed, bad, history.tally)
    }

    static func run(devices: Int) async throws -> [UInt64: [String]] {
        let seeds: [UInt64] = environment["MATEO_SEED"].flatMap { UInt64($0) }.map { [$0] } ?? (0..<UInt64(count)).map { $0 }
        return try await withThrowingTaskGroup(of: (UInt64, [String], Tally).self) { group in
            var next = seeds.makeIterator(), wrong: [UInt64: [String]] = [:], done = 0, total = Tally()
            for _ in 0..<(asked == nil ? 2 : ProcessInfo.processInfo.activeProcessorCount) {
                if let seed = next.next() { group.addTask { try await history(seed, devices: devices) } }
            }
            for try await (seed, bad, tally) in group {
                done += 1
                total = total + tally
                if !bad.isEmpty {
                    wrong[seed] = bad
                    print("seed \(seed), \(devices) devices: \(bad)")
                }
                if done.isMultiple(of: 1000) { print("\(done) histories of \(devices) devices, \(wrong.count) wrong") }
                if let seed = next.next() { group.addTask { try await history(seed, devices: devices) } }
            }
            print("\(done) histories of \(devices) devices: \(wrong.count) wrong. \(total)")
            return wrong
        }
    }

    @Test func twoDevices() async throws {
        #expect(try await Self.run(devices: 2) == [:])
    }

    @Test func threeDevices() async throws {
        #expect(try await Self.run(devices: 3) == [:])
    }
}
