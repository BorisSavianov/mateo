import ChessCore
import Foundation
@testable import GameSession
import Testing

/// Two people in a call, over a channel that loses, delays, doubles and reorders what it carries, with the app
/// going to the background now and then. A seed gives the same evening again.
struct FriendWorld {
    struct Device {
        var machine: LinkMachine
        var link: FriendLink
        let person = UUID()
        /// The number of the friend link's connection that the machine is on, or nil after it gave one up.
        var connection: Int?
        var retry: Int?
        var asleep = 0
        var saved: [String: LinkGame] = [:]
    }

    var devices: [LinkRole: Device]
    var random: LinkRandom
    var now = 0
    var flying: [(at: Int, to: LinkRole, data: Data)] = []
    var isCalm = false
    var wrong: Set<String> = []
    var games = 0, moves = 0, reconnects = 0

    init(seed: UInt64) {
        random = LinkRandom(state: seed &* 0x2545_F491_4F6C_DD1D)
        func device(_ role: LinkRole, _ seed: UInt64) -> Device {
            Device(machine: LinkMachine(role: role, device: role.other == .host ? "guest" : "host", play: .friend, seed: seed,
                                        begun: { "2027-01-05" }),
                   link: FriendLink(isHost: role == .host, instance: Int(seed % 1_000_000) + (role == .host ? 1 : 2_000_000)))
        }
        var start = LinkRandom(state: seed)
        devices = [.host: device(.host, start.next()), .guest: device(.guest, start.next())]
    }

    mutating func roll(_ bound: Int) -> Int { Int(random.next() % UInt64(bound)) }
    mutating func chance(_ permille: Int) -> Bool { !isCalm && roll(1000) < permille }
    var time: Duration { .milliseconds(now) }

    mutating func take(_ link: [FriendLink.Effect], _ role: LinkRole) {
        for effect in link {
            switch effect {
            case .opened(let number):
                devices[role]!.connection = number
                devices[role]!.retry = nil
                reconnects += 1
                act(role) { $0.connect(at: $1) }
            case .message(let data):
                guard devices[role]!.connection != nil, let message = LinkMessage(data) else { continue }
                act(role) { $0.receive(message, on: $0.connection, at: $1) }
            case .send(let data, _):
                if chance(30) { continue } // lost
                for _ in 0..<(chance(30) ? 2 : 1) {
                    flying.append((now + 30 + roll(isCalm ? 40 : 900) + (chance(15) ? 5_000 : 0), role.other, data))
                }
            case .full: wrong.insert("full")
            case .gone: wrong.insert("gone")
            }
        }
    }

    mutating func act(_ role: LinkRole, _ body: (inout LinkMachine, Duration) -> [LinkEffect]) {
        let used = devices[role]!.connection
        let effects = body(&devices[role]!.machine, time)
        if effects.contains(where: { if case .close = $0 { true } else { false } }) {
            devices[role]!.connection = nil
            devices[role]!.retry = now + 1_000
        }
        for effect in effects {
            switch effect {
            case .save(let game): devices[role]!.saved[game.id] = game
            case .discard(let id): devices[role]!.saved[id] = nil
            case .remember, .close: break
            case .send(let message):
                guard let used, let data = message.encoded() else { continue }
                take(devices[role]!.link.send(data, on: used), role)
            }
        }
        check(role)
    }

    /// No clock ever holds more than it began with plus an increment for each move, and no log an illegal event.
    mutating func check(_ role: LinkRole) {
        let machine = devices[role]!.machine
        guard let game = machine.current, let control = game.control, let clocks = machine.clocks(at: time) else { return }
        for side in Side.allCases {
            let moves = (game.game.moves.count + (side == .white ? 1 : 0)) / 2
            if clocks[side] > control.base * 1000 + control.increment * 1000 * moves { wrong.insert("clock gained time") }
        }
    }

    mutating func person(_ role: LinkRole) {
        let machine = devices[role]!.machine
        guard machine.isReady else { return }
        if machine.incoming != nil { return act(role) { $0.perform(.accept, at: $1) } }
        if !machine.isLive {
            if machine.outgoing == nil, roll(4) == 0 {
                games += 1
                let side: Side = roll(2) == 0 ? .white : .black
                let control = TimeControl("300+2")
                act(role) { $0.perform(.invite(side: side, control: control, start: nil), at: $1) }
            }
            return
        }
        if machine.drawOffered, roll(3) == 0 {
            let answer: LinkAction = roll(2) == 0 ? .acceptDraw : .declineDraw
            return act(role) { $0.perform(answer, at: $1) }
        }
        if roll(150) == 0 { return act(role) { $0.perform(.resign, at: $1) } }
        if roll(60) == 0 { return act(role) { $0.perform(.offerDraw, at: $1) } }
        guard machine.isMyTurn, let game = machine.current, !game.isOver else { return }
        let legal = game.game.position.legalMoves()
        let move = legal[roll(legal.count)]
        moves += 1
        act(role) { $0.perform(.move(move), at: $1) }
    }

    /// Every hundred milliseconds of an evening.
    mutating func step() {
        now += 100
        let due = flying.filter { $0.at <= now }.sorted { $0.at < $1.at }
        flying.removeAll { $0.at <= now }
        for message in due where devices[message.to]!.asleep <= now {
            take(devices[message.to]!.link.receive(message.data, from: devices[message.to.other]!.person), message.to)
        }
        for role in [LinkRole.host, .guest] {
            if devices[role]!.asleep > now { continue }
            if chance(1) {
                // The app leaves the front: the game stops, and later a new connection is made.
                act(role) { $0.disconnect(at: $1) }
                devices[role]!.connection = nil
                devices[role]!.asleep = now + 1_000 + roll(20_000)
                devices[role]!.retry = devices[role]!.asleep
                continue
            }
            if let retry = devices[role]!.retry, retry <= now {
                devices[role]!.retry = nil
                take(devices[role]!.link.connect(), role)
            }
            if let wake = devices[role]!.machine.nextWake, wake <= time { act(role) { $0.tick(at: $1) } }
            if roll(10) == 0 { person(role) }
        }
    }

    mutating func play() {
        take(devices[.guest]!.link.connect(), .guest)
        for _ in 0..<6_000 { step() } // ten minutes of trouble
        isCalm = true
        for _ in 0..<1_200 { // two quiet minutes in which nobody touches a board
            now += 100
            let due = flying.filter { $0.at <= now }.sorted { $0.at < $1.at }
            flying.removeAll { $0.at <= now }
            for message in due { take(devices[message.to]!.link.receive(message.data, from: devices[message.to.other]!.person), message.to) }
            for role in [LinkRole.host, .guest] {
                devices[role]!.asleep = 0
                if let retry = devices[role]!.retry, retry <= now {
                    devices[role]!.retry = nil
                    take(devices[role]!.link.connect(), role)
                }
                if let wake = devices[role]!.machine.nextWake, wake <= time { act(role) { $0.tick(at: $1) } }
            }
        }
        compare()
    }

    mutating func compare() {
        let host = devices[.host]!, guest = devices[.guest]!
        if !host.machine.isReady || !guest.machine.isReady { wrong.insert("never came together again") }
        for (id, theirs) in guest.saved {
            guard let mine = host.saved[id] else {
                wrong.insert("only the guest has it")
                continue
            }
            if !mine.log.starts(with: theirs.log) && !theirs.log.starts(with: mine.log) { wrong.insert("different moves") }
        }
        if let current = host.machine.current, current.hasMoves {
            if guest.machine.current?.id != current.id || guest.machine.current?.logText != current.logText { wrong.insert("wrong position") }
            else if guest.machine.current?.clocks != current.clocks { wrong.insert("wrong clock") }
        }
    }
}

@Suite struct FriendSimulationTests {
    /// `MATEO_FRIEND_EVENINGS=100000` runs more of them.
    private static let evenings = ProcessInfo.processInfo.environment["MATEO_FRIEND_EVENINGS"].flatMap(Int.init) ?? 300

    @Test func lostLateDoubledAndReorderedMessagesGiveNoWrongPositionOrClock() async {
        let results = await withTaskGroup(of: (UInt64, FriendWorld).self) { group in
            for seed in 0..<UInt64(Self.evenings) {
                group.addTask {
                    var world = FriendWorld(seed: seed)
                    world.play()
                    return (seed, world)
                }
            }
            var all: [(UInt64, FriendWorld)] = []
            for await result in group { all.append(result) }
            return all
        }
        let wrong = results.filter { !$0.1.wrong.isEmpty }.sorted { $0.0 < $1.0 }
        let games = results.reduce(0) { $0 + $1.1.games }, moves = results.reduce(0) { $0 + $1.1.moves }
        let reconnects = results.reduce(0) { $0 + $1.1.reconnects }
        print("Friend simulation: \(games) invitations, \(moves) moves, \(reconnects) connections; wrong \(wrong.prefix(5).map { "\($0.0): \($0.1.wrong.sorted())" })")
        #expect(wrong.isEmpty)
        #expect(games > Self.evenings && moves > Self.evenings * 20 && reconnects > Self.evenings * 3)
    }
}
