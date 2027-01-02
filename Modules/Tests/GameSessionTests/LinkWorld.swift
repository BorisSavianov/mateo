import ChessCore
import Foundation
@testable import GameSession

/// Phase 5's simulation of the link, with the real code: two machines, people at both who do what they like,
/// and a connection that delays, breaks, loses, repeats and delivers late, with locks, calls, restarts and
/// power cuts in between. Times are milliseconds. A seed gives the same evening again.
final class LinkWorld {
    /// Mistakes made on purpose, to see that the checks notice them.
    enum Sabotage: CaseIterable { case oldConnectionsCount, iPhoneSavesNothing, gameMessagesAreLost }

    final class Device {
        let role: LinkRole
        var machine: LinkMachine
        /// What is on disk, and what was there before the last save.
        var records: [String: LinkGame] = [:]
        var memory = LinkMemory()
        var previous: (records: [String: LinkGame], memory: LinkMemory) = ([:], LinkMemory())
        /// The connection this device is on, as the world numbers them, and the machine's number for each.
        var link: Int?
        var numbers: [Int: Int] = [:]
        var arrival = 0
        /// Locked or in a call: the app does nothing.
        var asleep = false
        var wake: Int?
        var life = 0
        var shownOpen: String?
        var thinkingSince: (game: String, at: Int)?

        init(_ role: LinkRole, _ machine: LinkMachine) {
            self.role = role
            self.machine = machine
        }
    }

    struct Made {
        let role: LinkRole
        let id: String
        let n: Int
        let event: GameEvent
    }

    struct Totals {
        var games = 0, events = 0, finished = 0, breaks = 0, restarts = 0, powerCuts = 0, locks = 0, connections = 0
        var gaps = 0, lengthChecks = 0, voids = 0, silent = 0, unanswered = 0, repeated = 0, late = 0
        var draws = 0, onTime = 0, resignations = 0, left = 0, resumed = 0, refused = 0

        static func + (a: Totals, b: Totals) -> Totals {
            var sum = a
            sum.games += b.games; sum.events += b.events; sum.finished += b.finished; sum.breaks += b.breaks
            sum.restarts += b.restarts; sum.powerCuts += b.powerCuts; sum.locks += b.locks; sum.connections += b.connections
            sum.gaps += b.gaps; sum.lengthChecks += b.lengthChecks; sum.voids += b.voids; sum.silent += b.silent
            sum.unanswered += b.unanswered; sum.repeated += b.repeated
            sum.late += b.late; sum.draws += b.draws; sum.onTime += b.onTime; sum.resignations += b.resignations
            sum.left += b.left; sum.resumed += b.resumed; sum.refused += b.refused
            return sum
        }
    }

    private let seed: UInt64
    private let sabotage: Sabotage?
    private let versions: (host: LinkVersion, guest: LinkVersion)
    private var random: LinkRandom
    private var now = 0
    private var queue = Queue()
    private var steps = 0
    private var host: Device!
    private var guest: Device!
    private var connection = 0
    private var up = false
    private var downSince = 0
    private var stopped = false
    /// When a move or a confirmation was last sent.
    private var lastEvent = 0
    private let clockChoices: [String?] = ["15+2", "60+2", "300+2", "600", nil]

    private(set) var wrong: Set<String> = []
    /// What happened, for one evening looked at closely.
    var trace: [String]?

    private func note(_ text: @autoclosure () -> String) { if trace != nil { trace!.append("\(now) \(text())") } }
    private(set) var totals = Totals()
    /// Every move and resignation made on a board.
    private var made: [Made] = []
    private var lostToPower: Set<String> = []
    /// Which devices a power cut took an event from. Gone from both, it's gone.
    private var cutBy: [String: Set<LinkRole>] = [:]
    private var offers: [String: [(by: LinkRole, n: Int)]] = [:]
    /// Time each device's clock ran for a game, seen from outside.
    private var thought: [String: [LinkRole: Int]] = [:]
    private var uncertain: Set<String> = []
    /// The events that vanished without a break, and their games. If the game is left before the next check of
    /// its length, nothing can notice.
    private var dropped: Set<String> = []
    private var droppedIn: Set<String> = []
    /// Games whose moves a power cut took from the Mac while the iPhone had them.
    private var forgotten: Set<String> = []
    /// Games the Mac ended before their first move, which aren't kept. An iPhone that had already moved can get
    /// its copy back through a power cut.
    private var unplayed: Set<String> = []

    init(seed: UInt64, sabotage: Sabotage? = nil, versions: (host: LinkVersion, guest: LinkVersion) = (.current, .current)) {
        self.seed = seed
        self.sabotage = sabotage
        self.versions = versions
        random = LinkRandom(state: seed &* 0x2545_F491_4F6C_DD1D)
        host = Device(.host, machine(.host))
        guest = Device(.guest, machine(.guest))
    }

    private func machine(_ role: LinkRole, memory: LinkMemory = LinkMemory(), games: [LinkGame] = []) -> LinkMachine {
        LinkMachine(role: role, device: role == .host ? "macdevic" : "phonedev", memory: memory, games: games,
                    version: role == .host ? versions.host : versions.guest, seed: random.next(), begun: { "2027-01-05" })
    }

    // MARK: Chance

    private func roll(_ bound: Int) -> Int { Int(random.next() % UInt64(bound)) }
    private func chance(_ permille: Int) -> Bool { roll(1000) < permille }
    private func pick<T>(_ all: [T]) -> T { all[roll(all.count)] }
    /// An interval around `mean`.
    private func pause(_ mean: Int) -> Int { Int(-Double(mean) * log(Double(roll(1_000_000) + 1) / 1_000_001)) + 1 }

    private func time(_ milliseconds: Int) -> Duration { .milliseconds(milliseconds) }
    private func device(_ role: LinkRole) -> Device { role == .host ? host : guest }

    private func at(_ delay: Int, _ action: @escaping (LinkWorld) -> Void) { queue.add(now + max(delay, 0), action) }

    private func run(until end: Int) {
        while let first = queue.first, first <= end {
            let (moment, action) = queue.remove()
            now = moment
            action(self)
            steps += 1
            if steps > 200_000 {
                wrong.insert("never settles")
                return
            }
        }
        now = end
    }

    // MARK: A device does something

    private func input(_ device: Device, _ body: (inout LinkMachine, Duration) -> [LinkEffect]) {
        let before = device.machine.current
        let effects = body(&device.machine, time(now))
        if trace != nil {
            for effect in effects {
                switch effect {
                case .discard(let id): note("\(device.role) discards \(id.prefix(4))")
                case .save(let game): note("\(device.role) saves \(game.id.prefix(4)) [\(game.logText)] \(game.clocks.white)/\(game.clocks.black)")
                case .remember(let memory): note("\(device.role) remembers open \(memory.open?.prefix(4) ?? "-") latest \(memory.latest?.prefix(4) ?? "-")")
                case .send(.ping): break
                case .send(let message): note("\(device.role)@\(device.link ?? -1) sends \(String(decoding: message.encoded()!, as: UTF8.self).prefix(160))")
                case .close(let why): note("\(device.role) closes: \(why)")
                }
            }
        }
        watch(device)
        for effect in effects {
            switch effect {
            case .save(let game):
                if device.role == .guest, sabotage == .iPhoneSavesNothing { break }
                device.previous = (device.records, device.memory)
                device.records[game.id] = game
            case .discard(let id):
                device.previous = (device.records, device.memory)
                device.records[id] = nil
            case .remember(let memory):
                device.memory = memory
            case .send(let message):
                send(message, from: device)
            case .close(let why):
                if why == "gap" { totals.gaps += 1 }
                if why == "different lengths" { totals.lengthChecks += 1 }
                if why == "silent" { totals.silent += 1 }
                if why == "no game" { totals.unanswered += 1 }
                // After an event that vanished, connecting again is the repair. Without one it's a fault.
                if why == "unreadable game" || dropped.isEmpty && (why == "another event" || why == "impossible event") { wrong.insert(why) }
                device.link = nil
            }
        }
        if let before, let after = device.machine.games[before.id], device.role == .guest,
           !after.logText.hasPrefix(before.logText) {
            totals.voids += 1
            uncertain.insert(after.id)
        }
        if device.role == .host, let before, let after = device.machine.games[before.id], after.isOver, !after.hasMoves {
            unplayed.insert(after.id)
        }
        check(device)
        schedule(device)
    }

    private func schedule(_ device: Device) {
        guard !device.asleep, let next = device.machine.nextWake else { return }
        let due = max(Int(next / .milliseconds(1)), now + 1)
        if let wake = device.wake, wake <= due, wake > now { return }
        device.wake = due
        let life = device.life
        queue.add(due) { world in
            guard device.life == life, device.wake == due, !device.asleep else { return }
            device.wake = nil
            world.input(device) { $0.tick(at: $1) }
        }
    }

    /// Adds up, from outside, the time each player's clock ran.
    private func watch(_ device: Device) {
        let running = device.machine.runningSince == nil ? nil : device.machine.memory.open
        if let since = device.thinkingSince, since.game != running {
            thought[since.game, default: [:]][device.role, default: 0] += now - since.at
            device.thinkingSince = nil
        }
        if device.thinkingSince == nil, let running { device.thinkingSince = (running, now) }
    }

    private func check(_ device: Device) {
        let machine = device.machine
        if let open = machine.memory.open {
            if let invitation = machine.memory.invitation,
               machine.memory.left.contains(invitation) || machine.memory.withdrawn.contains(invitation) {
                wrong.insert("back in a game that was left")
            }
            if machine.games[open]?.isOver == true { wrong.insert("finished game open") }
        }
        // Six seconds of silence end a connection, and a message may still arrive up to four seconds after the
        // break, so no clock may run much longer than the two together.
        if machine.runningSince != nil, !up, now - downSince > 11_000 { wrong.insert("clock ran while apart") }
        guard let game = machine.current, let clocks = machine.clocks(at: time(now)), let control = game.control else { return }
        for side in Side.allCases {
            let moves = (game.game.moves.count + (side == .white ? 1 : 0)) / 2
            if clocks[side] > control.base * 1000 + control.increment * 1000 * moves { wrong.insert("clock gained time") }
        }
    }

    // MARK: The connection

    private func send(_ message: LinkMessage, from: Device) {
        guard let link = from.link else { return }
        if sabotage == .gameMessagesAreLost, case .game = message { return }
        switch message {
        case .made, .played: lastEvent = now
        default: break
        }
        // Now and then an event vanishes without the connection breaking, which TCP rules out. The next checks
        // have to notice.
        if up, link == connection, chance(3) {
            switch message {
            case .made(let id, let n, let event, _), .played(let id, let n, let event, _):
                dropped.insert("\(id) \(n) \(event)")
                droppedIn.insert(id)
                return
            default: break
            }
        }
        guard let data = message.encoded() else {
            wrong.insert("message too large")
            return
        }
        let to = device(from.role.other)
        let delay = pick([2, 5, 20, 80, 300])
        from.arrival = max(from.arrival, now + delay)
        deliver(data, on: link, to: to, at: from.arrival)
        if chance(15) {
            totals.repeated += 1
            from.arrival += 1
            deliver(data, on: link, to: to, at: from.arrival)
        }
    }

    private func deliver(_ data: Data, on link: Int, to: Device, at moment: Int) {
        at(moment - now) { world in
            guard world.connection == link, world.up else {
                // The connection broke while this was under way: usually lost, sometimes late.
                if world.chance(250) {
                    world.totals.late += 1
                    world.at(world.roll(4_000)) { $0.arrive(data, on: link, at: to) }
                }
                return
            }
            // The other side is still opening the connection: its system keeps the message.
            if to.numbers[link] == nil, !to.asleep { return world.deliver(data, on: link, to: to, at: world.now + 10) }
            world.arrive(data, on: link, at: to)
        }
    }

    private func arrive(_ data: Data, on link: Int, at device: Device) {
        guard !device.asleep, var number = device.numbers[link], let message = LinkMessage(data) else { return }
        if sabotage == .oldConnectionsCount { number = device.machine.connection }
        if let record = message.record, let game = LinkGame(record: record), device.machine.games[game.id] == nil,
           let kept = device.records[game.id] {
            device.machine.know(kept)
        }
        if case .ping = message {} else { note("\(device.role) gets \(String(decoding: data, as: UTF8.self).prefix(60)) on \(link) (\(number)/\(device.machine.connection))") }
        input(device) { $0.receive(message, on: number, at: $1) }
    }

    private func join() {
        guard !up, !host.asleep, !guest.asleep else { return }
        connection += 1
        up = true
        totals.connections += 1
        let link = connection
        for (index, device) in (chance(500) ? [host!, guest!] : [guest!, host!]).enumerated() {
            at(index == 0 ? 0 : roll(60) + 1) { world in
                guard world.connection == link, world.up, !device.asleep else { return }
                device.link = link
                device.arrival = world.now
                world.input(device) { machine, time in
                    let effects = machine.connect(at: time)
                    device.numbers[link] = machine.connection
                    return effects
                }
            }
        }
    }

    private func breakLink() {
        guard up else { return }
        up = false
        downSince = now
        totals.breaks += 1
        note("link breaks")
    }

    private func cut() {
        guard !stopped else { return }
        if up {
            breakLink()
            for device in [host!, guest!] where chance(300) {
                let link = device.link
                at(roll(200)) { world in
                    if device.link == link { world.drop(device) }
                }
            }
            at(pick([200, 3_000, 9_000, 30_000])) { $0.join() }
        }
        at(pause(45_000)) { $0.cut() }
    }

    /// This device notices that the connection is gone.
    private func drop(_ device: Device) {
        device.link = nil
        input(device) { $0.disconnect(at: $1) }
    }

    /// A lock or a call: the app says goodbye to its clock and does nothing for a while.
    private func lock() {
        guard !stopped else { return }
        let device = chance(500) ? host! : guest!
        if !device.asleep {
            totals.locks += 1
            note("\(device.role) locked")
            drop(device)
            breakLink()
            device.asleep = true
            device.wake = nil
            at(pick([1_000, 8_000, 60_000])) { world in
                device.asleep = false
                world.join()
            }
        }
        at(pause(80_000)) { $0.lock() }
    }

    private func crash() {
        guard !stopped else { return }
        let device = chance(500) ? host! : guest!
        totals.restarts += 1
        note("\(device.role) restarts")
        if chance(300) {
            note("with a power cut")
            totals.powerCuts += 1
            let other = self.device(device.role.other)
            // The last save is lost, with whatever only it held.
            for (id, game) in device.records {
                let old = device.previous.records[id]
                let kept = old?.log.count ?? 0
                for index in kept..<max(kept, game.log.count) where other.records[id]?.log.dropFirst(index).first != game.log[index] {
                    lostToPower.insert("\(id) \(index) \(game.log[index].text)")
                }
                for index in game.log.indices where old?.log.dropFirst(index).first != game.log[index] {
                    cutBy["\(id) \(index) \(game.log[index].text)", default: []].insert(device.role)
                }
                if old != game {
                    uncertain.insert(id)
                    if device.role == .host, other.records[id].map({ $0.log.count > kept }) == true { forgotten.insert(id) }
                }
            }
            (device.records, device.memory) = device.previous
        }
        for id in device.machine.games.keys { uncertain.insert(id) }
        breakLink()
        device.life += 1
        device.wake = nil
        device.link = nil
        device.numbers = [:]
        device.thinkingSince = nil
        // A game without a move isn't kept.
        let games = device.records.values.compactMap { LinkGame(record: $0.record) }
        if games.count != device.records.count { wrong.insert("saved record unreadable") }
        device.machine = machine(device.role, memory: device.memory, games: games)
        device.shownOpen = nil
        at(pick([1_500, 6_000])) { $0.join() }
        at(pause(90_000)) { $0.crash() }
    }

    /// Whoever has noticed a loss connects again.
    private func heal() {
        if up, host.link == nil || guest.link == nil { breakLink() }
        if !up { at(100) { $0.join() } }
        at(1_000) { $0.heal() }
    }

    // MARK: The people

    private func person(_ role: LinkRole) {
        let device = self.device(role)
        if !stopped, !device.asleep { act(device) }
        at(pick([300, 700, 1_500, 5_000, 12_000])) { $0.person(role) }
    }

    private func perform(_ action: LinkAction, on device: Device) {
        input(device) { $0.perform(action, at: $1) }
    }

    private func act(_ device: Device) {
        let machine = device.machine
        if machine.isLive, let game = machine.current {
            if machine.drawOffered, chance(500) {
                perform(chance(300) ? .acceptDraw : .declineDraw, on: device)
            } else if chance(50), !machine.drawPending {
                offers[game.id, default: []].append((device.role, game.log.count))
                perform(.offerDraw, on: device)
            } else if chance(6) {
                made.append(Made(role: device.role, id: game.id, n: game.log.count,
                                 event: .end(Outcome(machine.side(in: game) == .white ? .black : .white, .resignation))))
                perform(.resign, on: device)
            } else if chance(12) {
                totals.left += 1
                perform(.finishLater, on: device)
            } else if machine.isMyTurn {
                let moves = game.game.position.legalMoves(), move = pick(moves)
                perform(.move(move), on: device)
                // Time may just have run out.
                if device.machine.games[game.id]?.log.dropFirst(game.log.count).first == .move(move) {
                    made.append(Made(role: device.role, id: game.id, n: game.log.count, event: .move(move)))
                }
            }
        } else if machine.memory.open != nil {
            if chance(20) {
                totals.left += 1
                perform(.finishLater, on: device)
            }
        } else if machine.isReady {
            if machine.incoming != nil {
                if chance(700) {
                    perform(.accept, on: device)
                } else if chance(500) {
                    perform(.decline, on: device)
                }
            } else if machine.outgoing != nil {
                if chance(80) { perform(.withdraw, on: device) }
            } else if chance(500) {
                let unfinished = machine.games.values.filter { !$0.isOver && $0.hasMoves }.map(\.id).sorted()
                if !unfinished.isEmpty, chance(500) {
                    totals.resumed += 1
                    perform(.resume(id: pick(unfinished)), on: device)
                } else {
                    perform(.invite(side: chance(500) ? .white : .black, control: pick(clockChoices).flatMap { TimeControl($0) },
                                    start: nil), on: device)
                }
            }
        }
    }

    // MARK: An evening

    /// Six minutes of play and trouble, then a quiet end.
    func play(minutes: Int = 6) {
        join()
        at(pause(45_000)) { $0.cut() }
        at(pause(80_000)) { $0.lock() }
        at(pause(90_000)) { $0.crash() }
        at(1_000) { $0.heal() }
        person(.host)
        person(.guest)
        run(until: minutes * 60_000)
        note("quiet")
        stopped = true
        run(until: minutes * 60_000 + 90_000)
        // One last new connection, so that both compare.
        breakLink()
        drop(host)
        drop(guest)
        run(until: now + 20_000)
        // A clock may still run out here. What it sends has to arrive before the two are compared.
        while lastEvent > now - 1_000 { run(until: now + 1_000) }
        judge()
    }

    private func judge() {
        for device in [host!, guest!] { watch(device) }
        if versions.host.common(with: versions.guest) != .use(1) {
            if !host.records.isEmpty || !guest.records.isEmpty { wrong.insert("played across versions") }
            if host.machine.updateNeeded == nil || host.machine.updateNeeded != guest.machine.updateNeeded { wrong.insert("no word to update") }
            totals.refused += 1
            return
        }
        guard up, host.machine.isReady, guest.machine.isReady else {
            wrong.insert("not connected at the end")
            return
        }
        let ours = host.machine, theirs = guest.machine
        if ours.memory.open != theirs.memory.open { wrong.insert("different game open") }
        if let latest = theirs.memory.latest, theirs.games[latest]?.hasMoves == true { compare(latest, exactly: true) }
        if let open = ours.memory.open { compare(open, exactly: true) }
        for id in Set(host.records.keys).union(guest.records.keys) {
            // The disk holds what the machine holds.
            for device in [host!, guest!] {
                guard let saved = device.records[id] else { continue }
                if device.machine.games[id]?.logText != saved.logText {
                    note("\(device.role) disk \(id.prefix(4)) [\(saved.logText)] memory [\(device.machine.games[id]?.logText ?? "none")]")
                    wrong.insert("saved game differs")
                }
            }
            compare(id, exactly: false)
        }
        totals.games = host.records.count
        totals.events = host.records.values.reduce(0) { $0 + $1.log.count }
        totals.finished = host.records.values.count(where: \.isOver)
        judgeMoves()
        judgeEnds()
    }

    /// The open and the latest game must be the same on both. An older one may wait for iCloud on the iPhone,
    /// but the Mac is never behind.
    private func compare(_ id: String, exactly: Bool) {
        let ours = host.machine.games[id], theirs = guest.machine.games[id]
        guard let theirs else {
            if exactly, ours?.hasMoves == true { wrong.insert("only one has the game") }
            return
        }
        guard let ours else {
            if !exactly, forgotten.contains(id) || unplayed.contains(id) || droppedIn.contains(id) { return }
            note("the Mac lacks \(id.prefix(4)) guest [\(theirs.logText)] exactly \(exactly)")
            if theirs.hasMoves { wrong.insert("the Mac lacks a game") }
            return
        }
        if exactly {
            if ours.logText != theirs.logText { wrong.insert("positions differ") }
            if ours.clocks != theirs.clocks, ours.control != nil { wrong.insert("clocks differ") }
        } else if !ours.log.starts(with: theirs.log), !ours.isOver, !forgotten.contains(id), !droppedIn.contains(id) {
            wrong.insert("the Mac is behind")
        }
    }

    /// Every move and resignation made on a board is in the Mac's game, once and in its place, unless a power
    /// cut wiped it or the game had ended first.
    private func judgeMoves() {
        for made in made {
            guard let game = host.machine.games[made.id] else {
                if unplayed.contains(made.id) || droppedIn.contains(made.id) { continue }
                let held = guest.machine.games[made.id]?.hasMoves == true
                if held ? !forgotten.contains(made.id) : !uncertain.contains(made.id) { wrong.insert("game lost") }
                continue
            }
            let at = made.n < game.log.count ? game.log[made.n] : nil
            if at == made.event { continue }
            // Nothing is kept of a game without a move, so closed everywhere is all a resignation can do to it.
            if made.event.isEnd, !game.hasMoves, host.machine.memory.open != made.id, guest.machine.memory.open != made.id { continue }
            // The other player's ending came first, and a power cut then took that ending from the Mac.
            if let ending = guest.machine.games[made.id]?.log.dropFirst(made.n).first, ending.isEnd,
               cutBy["\(made.id) \(made.n) \(ending.text)"]?.contains(.host) == true { continue }
            if dropped.contains("\(made.id) \(made.n) \(made.event.text)") { continue }
            if cutBy["\(made.id) \(made.n) \(made.event.text)"]?.count == 2 { continue }
            if game.isOver, made.n >= game.log.count - 1 { continue }
            if case .end = made.event, game.isOver { continue }
            if uncertain.contains(made.id), lostToPower.contains(where: { $0.hasPrefix(made.id) }) { continue }
            if forgotten.contains(made.id), guest.machine.games[made.id]?.log.dropFirst(made.n).first == made.event { continue }
            note("lost \(made.role) \(made.id.prefix(4)) \(made.n) \(made.event.text) host [\(game.logText)]")
            wrong.insert(made.event.isEnd ? "resignation lost" : "move lost")
        }
    }

    private func judgeEnds() {
        for (id, game) in host.records {
            guard let outcome = game.game.outcome else { continue }
            if outcome.reason == .agreement {
                totals.draws += 1
                let at = game.log.count - 1
                let standing = offers[id, default: []].filter { at - $0.n <= 1 && at >= $0.n }
                if standing.isEmpty { wrong.insert("draw without a standing offer") }
            }
            if outcome.reason == .resignation { totals.resignations += 1 }
            if outcome.reason == .time || outcome.reason == .timeMaterial { totals.onTime += 1 }
        }
        // In a game nothing went wrong with, each clock lost exactly what its owner thought.
        for (id, game) in host.records where !uncertain.contains(id) {
            guard let control = game.control else { continue }
            for role in [LinkRole.host, .guest] {
                let side = role == .host ? game.hostSide : game.hostSide.opposite
                let moves = game.game.moves.indices.count { ($0.isMultiple(of: 2)) == (side == .white) }
                let increments = max(0, moves - (side == .white ? 1 : 0)) * control.increment * 1000
                let expected = control.base * 1000 + increments - (thought[id]?[role] ?? 0)
                let slack = 2 * game.log.count + 2
                // A player's clock is what that player's own device says.
                guard let own = device(role).machine.games[id] else { continue }
                if own.clocks[side] < expected - slack { wrong.insert("a clock lost more than was used") }
                if !own.isOver, !game.isOver, !droppedIn.contains(id), own.clocks[side] > expected + slack { note("LESS \(role) \(id) side \(side) own \(own.clocks[side]) expected \(expected) thought \(thought[id]?[role] ?? 0) slack \(slack) log \(game.logText)"); wrong.insert("a clock lost less than was used") }
                if outcome(game, lostOnTime: side), expected > slack { wrong.insert("time called too early") }
            }
        }
    }

    private func outcome(_ game: LinkGame, lostOnTime side: Side) -> Bool {
        game.game.outcome == Outcome(side == .white ? .black : .white, .time)
    }
}

/// What is to happen, the earliest first.
private struct Queue {
    private var items: [(at: Int, number: Int, action: (LinkWorld) -> Void)] = []
    private var count = 0

    var first: Int? { items.first?.at }

    private func before(_ a: Int, _ b: Int) -> Bool { (items[a].at, items[a].number) < (items[b].at, items[b].number) }

    mutating func add(_ at: Int, _ action: @escaping (LinkWorld) -> Void) {
        count += 1
        items.append((at, count, action))
        var index = items.count - 1
        while index > 0, before(index, (index - 1) / 2) {
            items.swapAt(index, (index - 1) / 2)
            index = (index - 1) / 2
        }
    }

    mutating func remove() -> (Int, (LinkWorld) -> Void) {
        items.swapAt(0, items.count - 1)
        let item = items.removeLast()
        var index = 0
        while true {
            var least = index
            for child in [index * 2 + 1, index * 2 + 2] where child < items.count && before(child, least) { least = child }
            if least == index { return (item.at, item.action) }
            items.swapAt(index, least)
            index = least
        }
    }
}
