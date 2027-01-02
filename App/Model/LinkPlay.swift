// The game between your devices (`GameSession`) joined to the connection (`DeviceLink`) and to the database
// (`Storage`). No module may use two of these, so it's done here.
import DeviceLink
import Foundation
import GameSession
import Observation
import Storage
import Synchronization

/// A connection as the game sees it.
@MainActor
final class LinkWire: LinkChannel {
    let connection: LinkConnection

    init(_ connection: LinkConnection) { self.connection = connection }
    func send(_ message: Data) { try? connection.send(message) }
    func close() { connection.close() }
}

/// The database as the game sees it.
struct LinkDatabase: LinkStore {
    let database: GameDatabase
    /// A call with a friend keeps nothing for next time, and must not write over what your devices keep.
    var keepsMemory = true

    func save(_ record: Data) async throws { try await database.saveLinked(GameRecord(record)) }
    func discard(_ id: String) async throws { try await database.removeLinked(id) }
    func remember(_ memory: LinkMemory) async throws {
        if keepsMemory { try await database.keepLinkMemory(JSONEncoder().encode(memory)) }
    }
}

extension LinkRole {
    /// Between your own devices the Mac is the host and the iPhone the guest.
    static var thisDevice: LinkRole {
        #if os(macOS)
        .host
        #else
        .guest
        #endif
    }

    /// What the screen says when that device's app is too old.
    var updateText: String {
        self == .guest ? String(localized: "Update the app on your iPhone") : String(localized: "Update the app on your Mac")
    }

    /// The same in a call with a friend, where `own` is the side of this device.
    func updateText(ofFriendFor own: LinkRole) -> String {
        self == own ? String(localized: "Update Mateo to play with your friend") : String(localized: "Your friend needs to update Mateo")
    }
}

extension LinkedSession {
    /// The session with everything this device has of the games between your devices.
    static func open(_ database: GameDatabase) async throws -> LinkedSession {
        let memory = try await database.linkMemory().flatMap { try? JSONDecoder().decode(LinkMemory.self, from: $0) }
        let games = try await database.linkedGames().map(\.json.data)
        return LinkedSession(role: .thisDevice, device: database.deviceID, memory: memory ?? LinkMemory(), games: games,
                             store: LinkDatabase(database: database))
    }
}

/// The two minutes in which a key that isn't known yet may connect, to be paired with a code.
private final class PairingWindow: Sendable {
    private let until = Mutex<ContinuousClock.Instant?>(nil)

    var isOpen: Bool { until.withLock { $0.map { .now < $0 } ?? false } }
    func open() { until.withLock { $0 = .now + Pairing.lasts } }
    func close() { until.withLock { $0 = nil } }
}

/// Finds the other device, as the screens see it. The test version has a pretend one too.
@MainActor
protocol LinkCarrying: AnyObject {
    /// The six digits to compare, while pairing.
    var code: String? { get }
    var pairingFailed: Bool { get }
    /// This build or device has no Keychain to keep a key in.
    var hasNoKeys: Bool { get }
    /// You haven't allowed this app to use the local network.
    var isRefused: Bool { get }
    func start()
    func stop()
    func pair()
    func confirmCode()
    func denyCode()
}

/// Keeps a connection to the other device while the app is in front (D-055): the iPhone announces itself and the
/// Mac calls. Also the key's second upload (D-057) and pairing with a code.
@MainActor
@Observable
final class LinkCarrier: LinkCarrying {
    private(set) var code: String?
    private(set) var pairingFailed = false
    private(set) var hasNoKeys = false
    private(set) var isRefused = false

    private let session: LinkedSession
    private let keys = LinkKeychain()
    private let timer = SystemTimer()
    private let window = PairingWindow()
    private var running: Task<Void, Never>?
    private var uploading: Task<Void, Never>?
    private var upload = KeyUpload()
    private var connection: LinkConnection?
    private var pairing: Pairing?
    /// The iPhones the Mac has already called in this round.
    private var tried: Set<String> = []

    init(session: LinkedSession) { self.session = session }

    /// The app is in front.
    func start() {
        guard running == nil else { return }
        isRefused = false
        running = Task { await run() }
    }

    /// The device locks or the app leaves: the clock stops and the connection goes.
    func stop() {
        running?.cancel()
        running = nil
        session.leave()
        connection?.close()
        connection = nil
    }

    func pair() {
        pairingFailed = false
        code = nil
        window.open()
    }

    func confirmCode() {
        guard let connection, let effects = pairing?.confirm(at: timer.now) else { return }
        apply(effects, over: connection)
    }

    func denyCode() {
        guard let connection, let effects = pairing?.deny() else { return }
        apply(effects, over: connection)
    }

    private func run() async {
        guard let device = try? keys.device() else {
            hasNoKeys = true
            return
        }
        try? keys.publish()
        upload.search(at: timer.now)
        uploadAgain()
        #if os(macOS)
        await call(as: device)
        #else
        await announce(as: device)
        #endif
    }

    private func uploadAgain() {
        guard uploading == nil else { return }
        uploading = Task {
            while let next = upload.next {
                try? await timer.sleep(until: next)
                switch upload.tick(at: timer.now) {
                case .withdraw: try? keys.withdraw()
                case .publish: try? keys.publish()
                case nil: break
                }
            }
            uploading = nil
        }
    }

    #if os(macOS)
    private func call(as device: (id: String, identity: LinkIdentity)) async {
        while !Task.isCancelled {
            if let found = await find(besides: device.id) {
                let outgoing = LinkConnection(to: found.endpoint, identity: device.identity,
                                              trusted: { [keys] in keys.trusted() }, pairing: { [window] in window.isOpen })
                connection = outgoing
                await follow(outgoing, own: device.identity)
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func find(besides own: String) async -> LinkBrowser.Found? {
        let browser = LinkBrowser()
        browser.whenRefused = { [weak self] in Task { @MainActor in self?.isRefused = true } }
        browser.start()
        let limit = Task {
            try? await Task.sleep(for: .seconds(15))
            browser.stop()
        }
        defer {
            limit.cancel()
            browser.stop()
        }
        for await all in browser.found {
            let others = all.filter { !$0.name.hasSuffix(own) }
            // A device paired with a code has no name here: any other one is worth a call, and TLS decides.
            if let name = LinkBrowser.pick(others.map(\.name).sorted(), peers: keys.peers(), tried: &tried) {
                return others.first { $0.name == name }
            }
        }
        return nil
    }
    #else
    private func announce(as device: (id: String, identity: LinkIdentity)) async {
        while !Task.isCancelled {
            let host = LinkHost(identity: device.identity, trusted: { [keys] in keys.trusted() },
                                pairing: { [window] in window.isOpen }, serviceName: "chess-\(device.id)")
            host.whenRefused = { [weak self] in Task { @MainActor in self?.isRefused = true } }
            guard (try? await host.start()) != nil else {
                try? await Task.sleep(for: .seconds(5))
                continue
            }
            // Networks come and go: announce afresh when nobody has been connected for a while.
            let renew = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    if !Task.isCancelled, connection == nil { return host.stop() }
                }
            }
            for await incoming in host.connections {
                connection?.close()
                connection = incoming
                Task { await follow(incoming, own: device.identity) }
            }
            renew.cancel()
            host.stop()
        }
    }
    #endif

    private func follow(_ followed: LinkConnection, own: LinkIdentity) async {
        let wire = LinkWire(followed)
        for await event in followed.events {
            switch event {
            case .connected:
                isRefused = false
                if followed.isTrusted {
                    upload.appeared()
                    session.opened(wire)
                } else if let peer = followed.peerKey {
                    var fresh = Pairing(role: LinkRole.thisDevice == .host ? .mac : .iphone, own: own.publicKey, peer: peer)
                    let effects = fresh.start(at: timer.now)
                    pairing = fresh
                    apply(effects, over: followed)
                    giveUp(on: followed)
                }
            case .message(let data):
                if followed.isTrusted {
                    session.received(data, from: wire)
                } else if connection === followed, let effects = pairing?.receive(data, at: timer.now) {
                    apply(effects, over: followed)
                }
            case .closed:
                session.closed(wire)
                if connection === followed {
                    connection = nil
                    if pairing != nil { endPairing() }
                }
            }
        }
    }

    /// The two minutes are over, whether or not the other device has said anything.
    private func giveUp(on used: LinkConnection) {
        Task {
            try? await timer.sleep(until: timer.now + Pairing.lasts)
            if connection === used, let effects = pairing?.tick(at: timer.now) { apply(effects, over: used) }
        }
    }

    private func apply(_ effects: [PairingEffect], over used: LinkConnection) {
        for effect in effects {
            switch effect {
            case .send(let data): try? used.send(data)
            case .show(let digits): code = digits
            case .trust(let key):
                try? keys.trust(key)
                window.close()
                endPairing()
                used.close() // the next connection is an ordinary one
            case .failed:
                pairingFailed = true
                window.close()
                endPairing()
                used.close()
            }
        }
    }

    private func endPairing() {
        pairing = nil
        code = nil
    }
}
