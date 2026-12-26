#if MATEO_TEST
import BoardUI
import ChessCore
import DeviceLink
import Foundation
import Network
import Observation
import Storage
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The launch arguments of the test screen:
/// -devices opens it, -link and -cloud start a carrier, -run-link 100 and -run-cloud 100 let each device make
/// that many moves by itself (0: until stopped), -cloud-send-now sends without waiting for Apple's engine,
/// -ask-after 30 says how many quiet seconds to wait before asking iCloud, -pace 1 how many to wait before
/// this device's own next move through iCloud, -cloud-clean deletes the trial records, -republish-key publishes this device's key afresh, -new-key makes
/// a new one.
enum TrialOptions {
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    static var open: Bool { arguments.contains("-devices") }
    static var link: Bool { arguments.contains("-link") || runLink != nil }
    static var cloud: Bool { arguments.contains("-cloud") || runCloud != nil }
    static var sendNow: Bool { arguments.contains("-cloud-send-now") }
    static var republish: Bool { arguments.contains("-republish-key") }
    static var newKey: Bool { arguments.contains("-new-key") }
    static var clean: Bool { arguments.contains("-cloud-clean") }
    static var runLink: Int? { UserDefaults.standard.string(forKey: "run-link").flatMap(Int.init) }
    static var runCloud: Int? { UserDefaults.standard.string(forKey: "run-cloud").flatMap(Int.init) }
    static var askAfter: Double { UserDefaults.standard.string(forKey: "ask-after").flatMap(Double.init) ?? 30 }
    static var pace: Double { UserDefaults.standard.string(forKey: "pace").flatMap(Double.init) ?? 1 }
}

/// What the two devices say to each other, over the link and inside the iCloud record.
private struct TrialMessage: Codable {
    var k: String
    var game: TrialGame?
    var from: String
    /// When it was sent, or for an acknowledgement, received. Seconds since 1970.
    var at: Double
    var echo: Double?
}

/// The board followed on two devices, once over the direct link and once through iCloud. Both carriers can
/// run at once; the board shows one of them.
@MainActor
@Observable
final class DeviceTrial {
    enum Carrier: String, CaseIterable, Identifiable {
        case link = "Link", cloud = "iCloud"
        var id: Self { self }
    }

    static let shared = DeviceTrial()

    #if os(macOS)
    private static let isHost = true
    private static let side = Side.white
    #else
    private static let isHost = false
    private static let side = Side.black
    #endif

    let board = BoardController()
    var shown = Carrier.link { didSet { show(shown == .link ? link.game : cloud.game) } }

    private(set) var keyStatus = "Not looked for yet"
    private(set) var wifi = "Unknown"
    private(set) var linkStatus = "Off"
    private(set) var cloudStatus = "Off"
    private(set) var linkMoves = (sent: 0, received: 0)
    private(set) var cloudMoves = (sent: 0, received: 0)
    private(set) var linkTimes = "No moves yet"
    private(set) var cloudTimes = "No moves yet"
    private(set) var linkRunning = false
    private(set) var cloudRunning = false

    @ObservationIgnored private let log = TrialLog()
    @ObservationIgnored private var link = TrialLane(plays: side)
    @ObservationIgnored private var cloud = TrialLane(plays: side)
    @ObservationIgnored private var began = false

    @ObservationIgnored private var connection: LinkConnection?
    @ObservationIgnored private var linkTask: Task<Void, Never>?
    @ObservationIgnored private var linkMove: Task<Void, Never>?
    @ObservationIgnored private var linkTarget = 0
    @ObservationIgnored private var roundTrips: [Double] = []

    @ObservationIgnored private var sync: CloudSync?
    @ObservationIgnored private var cloudMove: Task<Void, Never>?
    @ObservationIgnored private var cloudTarget = 0
    @ObservationIgnored private var latencies: [Double] = []
    @ObservationIgnored private var lastCloudChange = Date()
    @ObservationIgnored private var asked = false

    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private let wifiMonitor = NWPathMonitor(requiredInterfaceType: .wifi)

    /// Called when the screen appears; the carriers asked for on the command line start by themselves.
    func begin() {
        guard !began else { return }
        began = true
        log.write("opened", ["build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"])
        keepAwake()
        watchNetwork()
        if TrialOptions.clean {
            Task { await clean() }
            return
        }
        if TrialOptions.link { startLink() }
        if TrialOptions.cloud { startCloud() }
        if let moves = TrialOptions.runLink { setLinkRun(true, moves: moves) }
        if let moves = TrialOptions.runCloud { setCloudRun(true, moves: moves) }
    }

    /// A move made on the board by hand goes to the carrier that is shown.
    func boardChanged() {
        let moves = board.game.moves.map(\.uci)
        switch shown {
        case .link: if link.made(moves) { sendGame() }
        case .cloud: if cloud.made(moves) { saveGame() }
        }
    }

    // MARK: The link

    func startLink() {
        guard linkTask == nil else { return }
        linkStatus = "Starting"
        linkTask = Task { await runLinkSide() }
    }

    func setLinkRun(_ on: Bool, moves: Int = 0) {
        linkRunning = on
        linkTarget = moves
        linkMoves = (0, 0)
        roundTrips = []
        log.write(on ? "link run starts" : "link run stopped", ["moves": moves])
        if on {
            startLink()
            scheduleLinkMove(after: .seconds(1))
        }
    }

    private func runLinkSide() async {
        let keys = LinkKeychain()
        let device: (id: String, identity: LinkIdentity)
        do {
            if TrialOptions.newKey {
                try keys.forget()
                log.write("key forgotten")
            }
            device = try keys.device()
            if TrialOptions.republish {
                try keys.withdraw()
                log.write("key withdrawn")
                try await Task.sleep(for: .seconds(30))
            }
            try keys.publish()
            log.write("key published", ["id": device.id, "known": keys.peers(), "synced": keys.published()])
        } catch {
            linkStatus = "No Keychain in this build"
            log.write("keychain refused", ["why": "\(error)"])
            return
        }
        Task { await watchForKey(keys) }
        Task { await watchSyncedKeys(keys) }
        Task { await reportLink() }
        #if os(iOS)
        await host(keys, device)
        #else
        await join(keys, device) // the Mac calls: the other way round fails without a network
        #endif
    }

    /// iCloud Keychain brings the other device's key in its own time. Note when it came.
    private func watchForKey(_ keys: LinkKeychain) async {
        let start = ContinuousClock.now
        while keys.trusted().isEmpty {
            keyStatus = "Waiting for iCloud Keychain"
            try? await Task.sleep(for: .seconds(2))
        }
        keyStatus = "Arrived"
        log.write("other key known", ["waited s": (ContinuousClock.now - start).seconds, "ids": keys.peers()])
    }

    /// Every arrival and removal, with its time, to measure how long iCloud Keychain takes.
    private func watchSyncedKeys(_ keys: LinkKeychain) async {
        var seen = keys.published()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            let now = keys.published()
            if now != seen { log.write("synced keys", ["synced": now]) }
            seen = now
        }
    }

    /// Where the run stands, so that a test made without anyone watching can be read afterwards.
    private func reportLink() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(10))
            let over = await connection?.interfaces() ?? "none"
            log.write("status", ["status": linkStatus, "over": over, "wifi": wifi, "sent": linkMoves.sent,
                                 "received": linkMoves.received, "game": "\(link.game.id.prefix(8)) \(link.game.log.count)"])
        }
    }

    #if os(iOS)
    private func host(_ keys: LinkKeychain, _ device: (id: String, identity: LinkIdentity)) async {
        while !Task.isCancelled {
            let host = LinkHost(identity: device.identity, trusted: { keys.trusted() }, serviceName: "chess-\(device.id)")
            do {
                try await host.start()
                log.write("announcing")
            } catch {
                log.write("cannot announce", ["why": "\(error)"])
                try? await Task.sleep(for: .seconds(5))
                continue
            }
            linkStatus = "Waiting for the Mac"
            // Networks come and go: announce afresh when nobody has been connected for a while.
            let renew = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    if connection == nil { return host.stop() }
                }
            }
            for await incoming in host.connections {
                connection?.close()
                connection = incoming
                Task { await follow(incoming, since: .now) }
            }
            renew.cancel()
        }
    }
    #else
    private func join(_ keys: LinkKeychain, _ device: (id: String, identity: LinkIdentity)) async {
        while !Task.isCancelled {
            linkStatus = "Looking for the iPhone"
            let start = ContinuousClock.now
            guard let found = await find(keys) else { continue }
            log.write("found", ["ms": (ContinuousClock.now - start).seconds * 1000, "on": found.interfaces])
            let outgoing = LinkConnection(to: found.endpoint, identity: device.identity, trusted: { keys.trusted() })
            connection = outgoing
            await follow(outgoing, since: .now)
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func find(_ keys: LinkKeychain) async -> LinkBrowser.Found? {
        let browser = LinkBrowser()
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
            let peers = keys.peers()
            if let match = all.first(where: { found in peers.contains { found.name.hasSuffix($0) } }) { return match }
        }
        return nil
    }
    #endif

    private func follow(_ followed: LinkConnection, since start: ContinuousClock.Instant) async {
        var up: ContinuousClock.Instant?
        for await event in followed.events {
            switch event {
            case .connected:
                up = .now
                linkStatus = "Connected"
                let used = await followed.interfaces()
                log.write("link connected", ["ms": (ContinuousClock.now - start).seconds * 1000, "over": used, "wifi": wifi])
                sendGame(counting: false) // both compare the whole game before anyone moves
                scheduleLinkMove(after: .seconds(1))
            case .message(let data):
                if connection === followed { received(data) }
            case .closed(let why):
                if connection === followed { connection = nil }
                linkStatus = connection == nil ? "Not connected" : "Connected"
                log.write("link closed", ["why": why, "up s": up.map { (ContinuousClock.now - $0).seconds } ?? 0, "wifi": wifi])
            }
        }
    }

    private func received(_ data: Data) {
        guard let message = try? JSONDecoder().decode(TrialMessage.self, from: data) else { return }
        let now = Date().timeIntervalSince1970
        if message.k == "ack", let echo = message.echo {
            let roundTrip = now - echo
            roundTrips.append(roundTrip * 1000)
            linkTimes = Self.summary(roundTrips, "there and back")
            // The other device's clock minus this one's, which iCloud's times are corrected by.
            log.write("link ack", ["ms": roundTrip * 1000, "offset ms": (message.at - echo - roundTrip / 2) * 1000])
        } else if message.k == "game", let game = message.game {
            let changed = link.receive(game, theirsWins: !Self.isHost)
            send(TrialMessage(k: "ack", from: TrialLog.device, at: now, echo: message.at))
            guard changed else { return }
            linkMoves.received += 1
            if shown == .link { show(link.game) }
            scheduleLinkMove(after: .milliseconds(250))
        }
    }

    private func sendGame(counting: Bool = true) {
        send(TrialMessage(k: "game", game: link.game, from: TrialLog.device, at: Date().timeIntervalSince1970))
        if counting { linkMoves.sent += 1 }
    }

    private func send(_ message: TrialMessage) {
        guard let connection, let data = try? JSONEncoder().encode(message) else { return }
        try? connection.send(data)
    }

    private func scheduleLinkMove(after pause: Duration) {
        guard linkRunning, linkMove == nil, connection != nil else { return }
        linkMove = Task {
            try? await Task.sleep(for: pause)
            linkMove = nil
            var random = SystemRandomNumberGenerator()
            guard linkRunning, connection != nil, link.moveByItself(using: &random) else { return }
            sendGame()
            if shown == .link { show(link.game) }
            if link.mustGoOn { scheduleLinkMove(after: pause) }
            if linkTarget > 0 && linkMoves.sent >= linkTarget {
                linkRunning = false
                try? await Task.sleep(for: .seconds(2)) // the last acknowledgement
                log.write("link run done", ["sent": linkMoves.sent, "received": linkMoves.received, "times": linkTimes])
            }
        }
    }

    // MARK: iCloud

    /// The container this build may use. Naming one without the permission would close the app.
    static var container: String? {
        let info = Bundle.main.infoDictionary
        guard info?["MateoAccount"] as? String == "icloud", let name = info?["MateoICloudContainer"] as? String, !name.isEmpty else { return nil }
        return name
    }

    private static var environment: String {
        Bundle.main.object(forInfoDictionaryKey: "MateoICloudEnvironment") as? String ?? "Development"
    }

    private func makeSync(_ container: String) -> CloudSync {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        let file = URL.applicationSupportDirectory.appending(path: "trial-sync-\(Self.environment).json")
        return CloudSync(container: container, zone: "trial", file: file)
    }

    func startCloud() {
        guard sync == nil else { return }
        guard let container = Self.container else {
            cloudStatus = "This build has no iCloud"
            log.write("no iCloud in this build")
            return
        }
        let sync = makeSync(container)
        self.sync = sync
        cloudStatus = "Starting"
        #if os(macOS)
        NSApplication.shared.registerForRemoteNotifications()
        #else
        UIApplication.shared.registerForRemoteNotifications()
        #endif
        Task {
            await sync.start()
            let account = await sync.account()
            cloudStatus = "\(Self.environment), \(account)"
            log.write("cloud started", ["environment": Self.environment, "account": account])
            for await event in sync.events { handle(event) }
        }
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await askIfLate()
            }
        }
    }

    func setCloudRun(_ on: Bool, moves: Int = 0) {
        cloudRunning = on
        cloudTarget = moves
        cloudMoves = (0, 0)
        latencies = []
        lastCloudChange = Date()
        log.write(on ? "cloud run starts" : "cloud run stopped", ["moves": moves])
        if on {
            startCloud()
            if Self.isHost { cloud = TrialLane(plays: Self.side) } // a run begins with a new game
            scheduleCloudMove(after: .seconds(5))
        }
    }

    /// A push from iCloud arrived. The engine fetches by itself; this only notes it.
    func pushed() {
        log.write("push")
    }

    private func handle(_ event: CloudEvent) {
        switch event {
        case .received(let item):
            take(item)
        case .conflict(let item):
            log.write("cloud conflict")
            take(item)
        case .saved(let item):
            if let message = try? JSONDecoder().decode(TrialMessage.self, from: item.body) {
                log.write("cloud saved", ["ms": (Date().timeIntervalSince1970 - message.at) * 1000])
            }
        case .note(let text):
            log.write("cloud note", ["text": text])
        }
    }

    private func take(_ item: CloudItem) {
        guard let message = try? JSONDecoder().decode(TrialMessage.self, from: item.body), let game = message.game,
              message.from != TrialLog.device, cloud.receive(game, theirsWins: true) else { return }
        let latency = (Date().timeIntervalSince1970 - message.at) * 1000
        lastCloudChange = Date()
        cloudMoves.received += 1
        latencies.append(latency)
        cloudTimes = Self.summary(latencies, "to arrive")
        log.write("cloud received", ["ms": latency, "asked": asked, "moves": game.log.count, "wifi": wifi])
        asked = false
        if shown == .cloud { show(cloud.game) }
        scheduleCloudMove(after: .seconds(TrialOptions.pace))
    }

    private func saveGame() {
        guard let sync else { return }
        let message = TrialMessage(k: "game", game: cloud.game, from: TrialLog.device, at: Date().timeIntervalSince1970)
        guard let body = try? JSONEncoder().encode(message) else { return }
        cloudMoves.sent += 1
        lastCloudChange = Date()
        Task {
            await sync.save(CloudItem(name: "trial-game", body: body))
            if TrialOptions.sendNow { try? await sync.send() }
        }
    }

    private func scheduleCloudMove(after pause: Duration) {
        guard cloudRunning, cloudMove == nil else { return }
        cloudMove = Task {
            try? await Task.sleep(for: pause)
            cloudMove = nil
            var random = SystemRandomNumberGenerator()
            guard cloudRunning, sync != nil, cloud.moveByItself(using: &random) else { return }
            saveGame()
            if shown == .cloud { show(cloud.game) }
            if cloud.mustGoOn { scheduleCloudMove(after: pause) }
            if cloudTarget > 0 && cloudMoves.sent >= cloudTarget {
                cloudRunning = false
                log.write("cloud run done", ["sent": cloudMoves.sent, "received": cloudMoves.received, "times": cloudTimes])
            }
        }
    }

    /// Nothing announced for a while, 30 s by default as the performance strategy aims at: ask, and say in the
    /// record that it had to be asked for.
    private func askIfLate() async {
        guard cloudRunning, let sync, Date().timeIntervalSince(lastCloudChange) > TrialOptions.askAfter else { return }
        lastCloudChange = Date()
        asked = true
        log.write("cloud asked")
        do { try await sync.fetch() } catch { log.write("cloud fetch failed", ["why": "\(error.localizedDescription)"]) }
    }

    private func clean() async {
        guard let container = Self.container else { return log.write("no iCloud in this build") }
        do {
            try await makeSync(container).deleteZone()
            log.write("trial records deleted", ["environment": Self.environment])
            cloudStatus = "Trial records deleted"
        } catch {
            log.write("trial records not deleted", ["why": "\(error.localizedDescription)"])
        }
    }

    // MARK: The rest

    private func show(_ game: TrialGame) {
        let onBoard = board.game.moves.map(\.uci)
        guard onBoard != game.log, let whole = game.game else { return }
        if game.log.starts(with: onBoard) && game.log.count - onBoard.count <= 2 {
            for move in whole.moves.dropFirst(onBoard.count) {
                board.activate(move.from)
                board.activate(move.to)
                if let promotion = move.promotion { board.choose(promotion) }
            }
        }
        if board.game.moves.map(\.uci) != game.log { board.restart(whole) }
    }

    private func watchNetwork() {
        wifiMonitor.pathUpdateHandler = { path in
            let joined = path.status == .satisfied
            Task { @MainActor in
                DeviceTrial.shared.wifi = joined ? "Joined" : "Not joined"
                DeviceTrial.shared.log.write("wifi", ["joined": joined])
            }
        }
        monitor.pathUpdateHandler = { path in
            let interfaces = path.availableInterfaces.map { "\($0.name) \($0.type)" }.joined(separator: ", ")
            let up = path.status == .satisfied
            Task { @MainActor in DeviceTrial.shared.log.write("network", ["up": up, "interfaces": interfaces]) }
        }
        wifiMonitor.start(queue: .main)
        monitor.start(queue: .main)
    }

    private func keepAwake() {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = true
        #else
        _ = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Device test")
        #endif
    }

    private static func summary(_ times: [Double], _ what: String) -> String {
        let sorted = times.sorted()
        return String(format: "%d, median %.0f ms %@, longest %.0f ms", sorted.count, sorted[sorted.count / 2], what, sorted.last ?? 0)
    }
}

private extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
#endif
