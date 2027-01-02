import ChessCore
import Foundation
@testable import GameSession

/// A Mac and an iPhone over a wire that only carries what a test lets through. Messages cross it as bytes.
struct LinkPair {
    var host: LinkMachine
    var guest: LinkMachine
    var time = Duration.seconds(10)
    /// What each device's store holds, as records.
    var saved: [LinkRole: [String: Data]] = [.host: [:], .guest: [:]]
    var memory: [LinkRole: LinkMemory] = [.host: LinkMemory(), .guest: LinkMemory()]
    var wire: [(to: LinkRole, connection: Int, data: Data)] = []
    var closed: [LinkRole: [String]] = [.host: [], .guest: []]
    var sent: [(from: LinkRole, message: LinkMessage)] = []

    init(guestVersion: LinkVersion = .current, hostVersion: LinkVersion = .current, play: LinkGame.Play = .devices) {
        host = LinkMachine(role: .host, device: "macdevic", play: play, version: hostVersion, seed: 1,
                           begun: { "2027-01-05T19:42:10+02:00" })
        guest = LinkMachine(role: .guest, device: "phonedev", play: play, version: guestVersion, seed: 2,
                            begun: { "2027-01-05T19:42:10+02:00" })
    }

    subscript(role: LinkRole) -> LinkMachine {
        get { role == .host ? host : guest }
        set { if role == .host { host = newValue } else { guest = newValue } }
    }

    mutating func take(_ effects: [LinkEffect], from role: LinkRole) {
        for effect in effects {
            switch effect {
            case .send(let message):
                sent.append((role, message))
                wire.append((role.other, self[role.other].connection, message.encoded()!))
            case .save(let game): saved[role]![game.id] = game.record
            case .discard(let id): saved[role]![id] = nil
            case .remember(let new): memory[role] = new
            case .close(let why): closed[role]!.append(why)
            }
        }
    }

    mutating func connect(deliver: Bool = true) {
        wire = []
        let first = host.connect(at: time), second = guest.connect(at: time)
        take(first, from: .host)
        take(second, from: .guest)
        if deliver { self.deliver() }
    }

    mutating func disconnect() {
        wire = []
        take(host.disconnect(at: time), from: .host)
        take(guest.disconnect(at: time), from: .guest)
    }

    /// Delivers once more the latest such message, as a connection that repeats would.
    mutating func again(from role: LinkRole, where matches: (LinkMessage) -> Bool) {
        let message = sent.last { $0.from == role && matches($0.message) }!.message
        take(self[role.other].receive(message, on: self[role.other].connection, at: time), from: role.other)
    }

    /// Delivers until nothing is under way, or only what goes to `only`.
    mutating func deliver(to only: LinkRole? = nil) {
        while let index = wire.firstIndex(where: { only == nil || $0.to == only }) {
            let (to, connection, data) = wire.remove(at: index)
            guard let message = LinkMessage(data) else { continue }
            take(self[to].receive(message, on: connection, at: time), from: to)
        }
    }

    mutating func act(_ role: LinkRole, _ action: LinkAction, deliver: Bool = true) {
        take(self[role].perform(action, at: time), from: role)
        if deliver { self.deliver() }
    }

    mutating func play(_ uci: String, deliver: Bool = true) {
        let role: LinkRole = host.current!.turn == host.current!.hostSide ? .host : .guest
        act(role, .move(Move(uci: uci)!), deliver: deliver)
    }

    mutating func wait(_ seconds: Double) { time += .seconds(seconds) }

    /// Connected, with a game the Mac invited to and the iPhone accepted.
    static func playing(host side: Side = .white, clock: String? = "600+2") -> LinkPair {
        var pair = LinkPair()
        pair.connect()
        pair.act(.host, .invite(side: side, control: clock.flatMap { TimeControl($0) }, start: nil))
        pair.act(.guest, .accept)
        return pair
    }

    /// Both ends hold the same events and the same clocks.
    var agrees: Bool {
        host.current?.id == guest.current?.id && host.current?.logText == guest.current?.logText
            && host.current?.clocks == guest.current?.clocks
    }
}
