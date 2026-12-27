import ChessCore
import Foundation
import GameSession
import Storage
import Testing
@testable import MateoTest

/// A game between your devices as the app runs it, with the pretend other device in this one.
@MainActor @Suite(.serialized) struct LinkModelTests {
    let folder = URL.temporaryDirectory.appending(path: "LinkModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    func link(_ script: String, isOn: Bool = true) async throws -> (link: LinkModel, carrier: PretendCarrier, database: GameDatabase) {
        let database = try await GameDatabase.open(in: folder, keptDeviceID: nil, hasKeychain: false)
        let session = try await LinkedSession.open(database), carrier = PretendCarrier(session: session, script: script)
        let link = LinkModel(session: session, carrier: carrier, isOn: isOn)
        link.side = .white
        link.appeared()
        return (link, carrier, database)
    }

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    static func move(_ text: String) -> Move { Move(uci: text)! }

    @Test func itLooksForNothingBeforeYouChooseIt() async throws {
        let (link, _, _) = try await link("accept", isOn: false)
        try await Task.sleep(for: .milliseconds(100))
        #expect(!link.session.isConnected)
        var remembered = false
        link.onTurnedOn = { remembered = true }
        link.turnOn()
        try await until("the other device") { link.session.isConnected }
        #expect(remembered)
    }

    @Test func aGameFromTheInvitationToMate() async throws {
        let (link, _, database) = try await link("accept e7e5 b8c6 g8f6")
        var shown = 0, held: [String?] = []
        link.onLive = { shown += 1 }
        link.onHold = { if held.last != $0 { held.append($0) } }
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the game") { link.session.isLive }
        #expect(shown == 1 && link.table != nil && !link.canResign)
        for (index, move) in ["e2e4", "f1c4", "d1h5", "h5f7"].enumerated() {
            try await until("your turn") { link.session.isYourTurn && link.session.isLive }
            link.board.play(Self.move(move))
            try await until("the reply") { link.isOver || link.moves.count == 2 * index + 2 }
        }
        #expect(link.isOver && link.board.beatenKing == Square("e8"))
        #expect(link.moves == ["e4", "e5", "Bc4", "Nc6", "Qh5", "Nf6", "Qxf7#"])
        let id = try #require(link.table)
        #expect(held.contains(id) && held.last == .some(nil)) // iCloud gets it once it's over
        link.done()
        #expect(link.table == nil)
        await link.session.finishWork()
        let record = try #require(try await database.game(id))
        #expect(record.kind == .devices && record.result == "1-0" && record.played == .white)
    }

    @Test func aRefusalIsSaidAndATakenBackInvitationIsnt() async throws {
        let (link, _, _) = try await link("decline")
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the refusal") { link.note != nil }
        #expect(!link.isWaiting && link.table == nil)
        link.invite()
        #expect(link.note == nil && link.isWaiting)
        link.withdraw()
        #expect(link.note == nil && !link.isWaiting)
    }

    @Test func aLostLinkStopsTheClocksAndTheGameGoesOnAfterwards() async throws {
        let (link, carrier, _) = try await link("accept e7e5")
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the game") { link.session.isLive }
        link.board.play(Self.move("e2e4"))
        try await until("the reply") { link.moves.count == 2 && link.session.isYourTurn }
        carrier.lose()
        try await until("the loss") { !link.session.isConnected }
        #expect(link.table != nil && link.board.movers.isEmpty)
        let before = link.session.clocks
        try await Task.sleep(for: .milliseconds(120))
        #expect(link.session.clocks == before)
        carrier.connect()
        try await until("the way back") { link.session.isLive }
        #expect(link.moves == ["e4", "e5"] && link.board.movers == [.white])
    }

    @Test func anUnfinishedGameGoesOnOnlyByInvitation() async throws {
        let (link, _, database) = try await link("accept e7e5")
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the game") { link.session.isLive }
        link.board.play(Self.move("e2e4"))
        try await until("the reply") { link.moves.count == 2 }
        let id = try #require(link.table)
        link.finishLater()
        #expect(link.table == nil && !link.session.isOpen)
        await link.session.finishWork()
        #expect(try await database.unfinishedGames().map(\.id) == [id])
        link.resume(id)
        try await until("the game again") { link.session.isLive }
        #expect(link.table == id && link.moves == ["e4", "e5"])
    }

    @Test func leavingTheAppStopsEverythingAndComingBackGoesOn() async throws {
        let (link, _, _) = try await link("accept e7e5")
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the game") { link.session.isLive }
        link.board.play(Self.move("e2e4"))
        try await until("the reply") { link.moves.count == 2 }
        await link.left()
        #expect(!link.session.isConnected && link.table != nil)
        link.appeared()
        try await until("the way back") { link.session.isLive }
        #expect(link.moves.count == 2)
    }

    @Test func lookingBackHoldsThePiecesStill() async throws {
        let (link, _, _) = try await link("accept e7e5")
        try await until("the other device") { link.session.isConnected }
        link.invite()
        try await until("the game") { link.session.isLive }
        link.board.play(Self.move("e2e4"))
        try await until("the reply") { link.moves.count == 2 && link.session.isYourTurn }
        link.step(-1)
        #expect(link.lookingBack && link.board.movers.isEmpty && link.shown.moves.count == 1)
        link.step(1)
        #expect(!link.lookingBack && link.board.movers == [.white])
    }

    @Test func theAppOpensItOnPlayAndKeepsAComputerGameForLater() async throws {
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent("") })
        await app.open()
        #expect(app.link != nil && app.link?.isOn == false)
        app.openLink()
        #expect(app.place == .link)
        app.closeLink()
        #expect(app.place == .play)
    }
}
