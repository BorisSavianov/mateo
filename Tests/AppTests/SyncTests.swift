import ChessCore
import Foundation
import GameSession
@testable import Storage
import Testing
@testable import MateoTest

/// Two copies of the app and a pretend iCloud between them.
@MainActor @Suite struct SyncTests {
    let cloud = PretendCloud()

    struct Copy {
        let app: AppModel
        let service: PretendService
        /// Sends what waits, or takes in what came, as Apple's engine does when it chooses to.
        func send() async throws {
            await app.finishKeeping()
            for _ in 0..<100 where service.engine == nil { try await Task.sleep(for: .milliseconds(5)) }
            await app.sync?.left()
            _ = await service.engine?.run()
        }
        @MainActor func receive() async throws {
            let before = app.sync?.arrivals ?? 0
            await app.sync?.opened()
            for _ in 0..<200 where app.sync?.arrivals == before { try await Task.sleep(for: .milliseconds(5)) }
            await app.arrived()
        }
    }

    func copy(_ replies: String = "") async -> Copy {
        let service = PretendService(cloud), folder = URL.temporaryDirectory.appending(path: "SyncTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.sync-test-\(UUID().uuidString)"), cloud: { service },
                           opponent: { _, _ in ScriptedOpponent(replies) })
        await app.open()
        return Copy(app: app, service: service)
    }

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    func play(_ copy: Copy, _ move: String, then count: Int) async throws {
        let game = try #require(copy.app.game)
        game.board.play(Move(uci: move)!)
        try await until("\(count) moves") { game.game.moves.count == count }
        await game.session.finishSaving()
    }

    func start(_ copy: Copy) async throws {
        copy.app.pace = .instant
        copy.app.choice.side = .white
        copy.app.startGame()
    }

    @Test func settingsAndGamesArrive() async throws {
        let mac = await copy("e7e5"), phone = await copy()
        try await start(mac)
        try await play(mac, "e2e4", then: 2)
        try await mac.send()
        try await phone.receive()
        #expect(phone.app.pace == .instant)
        #expect(phone.app.unfinished.map(\.state?.logText) == ["e2e4 e7e5"])
    }

    @Test func theOpenGameGoesOnWhereTheOtherDeviceLeftIt() async throws {
        let mac = await copy("e7e5 b8c6"), phone = await copy("e7e5 b8c6")
        try await start(mac)
        try await play(mac, "e2e4", then: 2)
        try await mac.send()
        try await phone.receive()
        phone.app.resume(try #require(phone.app.unfinished.first))
        try await play(phone, "g1f3", then: 4)
        try await phone.send()
        try await mac.receive()
        let game = try #require(mac.app.game)
        #expect(game.game.moves.count == 4)
        #expect(game.notice == "Continued on your \(AppModel.otherDevice)")
        #expect(mac.app.place == .game)
    }

    /// Both devices played on from the same position. Neither loses a move.
    @Test func bothPlayedOn() async throws {
        let mac = await copy("e7e5 b8c6 g8f6"), phone = await copy("e7e5 g8f6 b8c6")
        try await start(mac)
        try await play(mac, "e2e4", then: 2)
        try await mac.send()
        try await phone.receive()
        phone.app.resume(try #require(phone.app.unfinished.first))
        try await play(phone, "g1f3", then: 4)
        try await phone.send()
        try await play(mac, "f1c4", then: 4)
        try await mac.receive()
        // The board still shows what was played here, and going on works.
        #expect(mac.app.game?.game.moves.map(\.uci).prefix(3) == ["e2e4", "e7e5", "f1c4"])
        try await play(mac, "d1h5", then: 6)
        #expect(mac.app.game?.savingProblem == nil)
        await mac.app.refresh()
        #expect(Set(mac.app.unfinished.compactMap { $0.state?.logText }) == ["e2e4 e7e5 g1f3 g8f6", "e2e4 e7e5 f1c4 b8c6 d1h5 g8f6"])
    }

    /// The other device's moves are in the database before the board knows.
    @Test func aMoveOnAnOutdatedBoardIsSaved() async throws {
        let mac = await copy("e7e5 b8c6"), phone = await copy("e7e5 b8c6")
        try await start(mac)
        try await play(mac, "e2e4", then: 2)
        try await mac.send()
        try await phone.receive()
        phone.app.resume(try #require(phone.app.unfinished.first))
        try await play(phone, "g1f3", then: 4)
        try await phone.send()
        await mac.app.sync?.opened()
        try await Task.sleep(for: .milliseconds(50))
        try await play(mac, "f1c4", then: 4)
        #expect(mac.app.game?.savingProblem == nil)
        await mac.app.refresh()
        #expect(mac.app.unfinished.count == 2)
    }

    @Test func withoutICloudThereIsNoSync() async {
        let folder = URL.temporaryDirectory.appending(path: "SyncTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), cloud: { nil })
        await app.open()
        #expect(app.sync == nil)
    }
}
