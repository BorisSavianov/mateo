import ChessCore
import Foundation
@testable import GameSession

/// A Mac and an iPhone over a wire that only carries what a test lets through. Messages cross it as bytes.
struct LinkPair {
    var mac: LinkMachine
    var phone: LinkMachine
    var time = Duration.seconds(10)
    /// What each device's store holds, as records.
    var saved: [LinkRole: [String: Data]] = [.mac: [:], .iphone: [:]]
    var memory: [LinkRole: LinkMemory] = [.mac: LinkMemory(), .iphone: LinkMemory()]
    var wire: [(to: LinkRole, connection: Int, data: Data)] = []
    var closed: [LinkRole: [String]] = [.mac: [], .iphone: []]
    var sent: [(from: LinkRole, message: LinkMessage)] = []

    init(phoneVersion: LinkVersion = .current, macVersion: LinkVersion = .current) {
        mac = LinkMachine(role: .mac, device: "macdevic", version: macVersion, seed: 1, begun: { "2027-01-05T19:42:10+02:00" })
        phone = LinkMachine(role: .iphone, device: "phonedev", version: phoneVersion, seed: 2, begun: { "2027-01-05T19:42:10+02:00" })
    }

    subscript(role: LinkRole) -> LinkMachine {
        get { role == .mac ? mac : phone }
        set { if role == .mac { mac = newValue } else { phone = newValue } }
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
        let first = mac.connect(at: time), second = phone.connect(at: time)
        take(first, from: .mac)
        take(second, from: .iphone)
        if deliver { self.deliver() }
    }

    mutating func disconnect() {
        wire = []
        take(mac.disconnect(at: time), from: .mac)
        take(phone.disconnect(at: time), from: .iphone)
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
        let role: LinkRole = mac.current!.turn == mac.current!.macSide ? .mac : .iphone
        act(role, .move(Move(uci: uci)!), deliver: deliver)
    }

    mutating func wait(_ seconds: Double) { time += .seconds(seconds) }

    /// Connected, with a game the Mac invited to and the iPhone accepted.
    static func playing(mac side: Side = .white, clock: String? = "600+2") -> LinkPair {
        var pair = LinkPair()
        pair.connect()
        pair.act(.mac, .invite(side: side, control: clock.flatMap { TimeControl($0) }, start: nil))
        pair.act(.iphone, .accept)
        return pair
    }

    /// Both ends hold the same events and the same clocks.
    var agrees: Bool {
        mac.current?.id == phone.current?.id && mac.current?.logText == phone.current?.logText
            && mac.current?.clocks == phone.current?.clocks
    }
}
