import BoardUI
import ChessCore
import Foundation
import GameSession
import Storage
import Testing
@testable import MateoTest

/// The app without its screens: games begin, wait, go on and end, and everything is there at the next start.
@MainActor @Suite struct AppModelTests {
    let folder = URL.temporaryDirectory.appending(path: "AppModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    func app(_ replies: String = "") async -> AppModel {
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent(replies) })
        await app.open()
        app.pace = .instant
        app.choice.side = .white
        return app
    }

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    func start(_ app: AppModel) async throws -> GameModel {
        app.chooseNewGame()
        try await until("New game opens") { app.place == .newGame }
        app.startGame()
        return try #require(app.game)
    }

    static func move(_ text: String) -> Move { Move(uci: text)! }

    @Test func aGameFromTheFirstMoveToMate() async throws {
        let app = await app("e7e5 b8c6 g8f6"), game = try await start(app)
        #expect(app.place == .game && game.you == .white)
        for (index, move) in ["e2e4", "f1c4", "d1h5", "h5f7"].enumerated() {
            game.board.play(Self.move(move))
            try await until("the reply") { game.isOver || game.game.moves.count == 2 * index + 2 }
        }
        #expect(game.isOver && game.board.beatenKing == Square("e8"))
        #expect(game.moves == ["e4", "e5", "Bc4", "Nc6", "Qh5", "Nf6", "Qxf7#"])
        #expect(game.opening == "Italian Game" || game.opening?.isEmpty == false)
        app.finishLater()
        try await until("Play") { app.place == .play }
        #expect(app.unfinished.isEmpty) // a finished game isn't listed
    }

    @Test func aGameWaitsAndGoesOnAfterANewStart() async throws {
        let first = await app("e7e5"), game = try await start(first)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        first.finishLater()
        try await until("Play") { first.place == .play }
        #expect(first.board.game.moves.count == 2) // the board on Play shows it

        let second = await app("e7e5 b8c6")
        let saved = try #require(second.unfinished.first)
        #expect(second.unfinished.count == 1 && saved.state?.logText == "e2e4 e7e5")
        second.resume(saved)
        let again = try #require(second.game)
        #expect(again.clock[.white] != nil)
        again.board.play(Self.move("g1f3"))
        try await until("the reply") { again.game.moves.count == 4 }
    }

    /// Ten games count before the app suggests anybody (D-009).
    @Test func aFairOpponentAfterTenGames() async throws {
        let app = await app(), database = try #require(app.database)
        for index in 0..<10 {
            app.chooseNewGame()
            try await until("New game opens") { app.place == .newGame }
            #expect(app.fairOpponent == nil)
            app.cancelNewGame()
            let record = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: ComputerPlayer(setting: 1400, label: 1250, pace: "natural"))
            try await database.savePlay(of: record, log: "e2e4 e7e5 \(index % 2 == 0 ? "1-0" : "0-1"):resignation", left: [nil, nil], now: nil)
        }
        app.chooseNewGame()
        try await until("New game opens") { app.place == .newGame }
        let fair = try #require(app.fairOpponent)
        #expect((1150...1300).contains(fair))
    }

    @Test func aGameWithoutAMoveIsNotKept() async throws {
        let app = await app()
        _ = try await start(app)
        app.finishLater()
        try await until("Play") { app.place == .play }
        #expect(app.unfinished.isEmpty)
    }

    @Test func startingAgainPutsTheOldGameAway() async throws {
        let app = await app("e7e5"), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        app.startAgain()
        try await until("the new game") { app.game !== game }
        let next = try #require(app.game)
        #expect(next.game.moves.isEmpty && next.you == .white && next.record.clock == "600+0" && next.record.id != game.record.id)
        app.finishLater()
        try await until("Play") { app.place == .play }
        #expect(app.unfinished.isEmpty)
    }

    @Test func startingAgainBeforeTheFirstMoveIsANewGameToo() async throws {
        let app = await app(), game = try await start(app)
        app.startAgain()
        try await until("the new game") { app.game !== game }
        #expect(app.game != nil && app.place == .game)
    }

    @Test func lookingBackLeavesTheGameAsItIs() async throws {
        let app = await app("e7e5 b8c6"), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        game.step(-2)
        #expect(game.lookingBack && game.board.game.moves.isEmpty && game.game.moves.count == 2)
        game.board.play(Self.move("d2d4")) // nothing can be moved in the past
        #expect(game.game.moves.count == 2)
        game.step(1)
        #expect(game.lastMove == "Pawn to e4" && game.place == 1)
        game.returnToGame()
        #expect(!game.lookingBack && game.board.game.moves.count == 2)
        game.board.play(Self.move("g1f3"))
        try await until("the reply") { game.game.moves.count == 4 }
    }

    @Test func aTakebackGoesBackToYourMove() async throws {
        let app = await app("e7e5"), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        game.step(-1)
        game.takeBack()
        #expect(!game.lookingBack && game.game.moves.count == 2)
        game.takeBack()
        #expect(game.game.moves.isEmpty && game.board.game.moves.isEmpty && game.moves.isEmpty && game.isYourTurn)
    }

    @Test func leavingTheAppStopsTheClocks() async throws {
        let app = await app("e7e5"), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        await app.disappeared()
        #expect(game.session.state.isPaused)
        let left = game.session.clocks
        try await Task.sleep(for: .milliseconds(50))
        #expect(game.session.clocks == left)
        app.appeared()
        #expect(!game.session.state.isPaused)
    }

    @Test func anOpponentThatFailsCanBeAskedAgain() async throws {
        let app = await app(""), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the failure") { game.session.opponentFailed }
        #expect(GameWording.status(for: .black, you: .white, in: game.shown, lastMove: game.lastMove, failed: true) == "Couldn't find a move")
        game.askAgain()
        #expect(!game.session.opponentFailed)
    }

    @Test func settingsAndChoicesAreKept() async throws {
        let first = await app()
        first.choice.strength = .about(1500)
        first.haptics = false
        first.highContrast = true
        await first.finishKeeping()
        let second = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent("") })
        await second.open()
        #expect(second.choice.strength == .about(1500) && second.choice.side == .white && second.pace == .instant)
        #expect(!second.haptics && second.highContrast)
    }

    /// Dragging along the ruler changes the strength many times in a moment. The last one counts.
    @Test func theLastOfManyQuickChangesCounts() async throws {
        let app = await app()
        for round in 0..<20 {
            for strength in stride(from: 600, through: 2050, by: 50) { app.choice.strength = .about(strength) }
            app.choice.strength = .about(700 + 50 * round)
            await app.finishKeeping()
            #expect(try await app.database?.setting("new")?["strength"]?.int == 700 + 50 * round)
        }
    }

    // MARK: Hints, draws and resigning

    /// An app whose hint is always g1f3, whatever the position.
    func helped(_ replies: String = "e7e5", hint: String = "g1f3", draws: Bool = false, gives: Bool = false) async -> AppModel {
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), hint: { _ in [Move(uci: hint)!] },
                           opponent: { _, _ in ScriptedOpponent(replies, draws: draws, gives: gives) })
        await app.open()
        app.pace = .instant
        app.choice.side = .white
        return app
    }

    @Test func aHintGivesTheIdeaThenThePieceThenTheSquare() async throws {
        let app = await helped(), game = try await start(app), knight = Self.move("g1f3")
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        game.showHint()
        #expect(game.hint == .asked && !game.canHint)
        try await until("the hint") { game.ladder?.rung == 1 }
        #expect(game.board.hint == nil && game.canHint && game.ladder?.move == knight)
        #expect(game.board.announcement?.text == game.ladder?.idea)
        #expect(game.session.aids == [2]) // the idea is already help
        game.showHint()
        #expect(game.board.hint == .init(from: Square("g1")!))
        #expect(game.board.announcement?.text == "Try the knight on g1")
        game.showHint()
        #expect(game.board.hint == .init(from: Square("g1")!, to: Square("f3")!) && !game.canHint)
        #expect(game.session.aids == [2]) // one hint, however often you press
        game.board.play(knight)
        #expect(game.hint == .none && game.board.hint == nil)
        await game.leave()
        #expect(try await app.database?.game(game.record.id)?.aids == [2])
        // It's still known after the next start.
        await app.refresh()
        app.resume(try #require(app.unfinished.first))
        #expect(app.game?.session.aids == [2])
    }

    @Test func lookingBackOrAnImpossibleMoveGivesNoHint() async throws {
        let app = await helped(hint: "a1a8"), game = try await start(app)
        game.showHint()
        try await until("the answer") { game.hint == .failed }
        #expect(game.session.aids.isEmpty && game.canHint)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        game.step(-1)
        #expect(!game.canHint)
        game.showHint()
        #expect(game.hint == .none)
    }

    @Test func aDrawByAgreementEndsTheGame() async throws {
        let app = await helped(draws: true), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        game.offerDraw()
        try await until("the answer") { game.isOver }
        #expect(game.game.outcome == Outcome(.draw, .agreement))
    }

    @Test func theComputerResignsOnlyWithTheSettingOn() async throws {
        let app = await helped("e7e5 b8c6", gives: true), game = try await start(app)
        game.board.play(Self.move("e2e4"))
        try await until("the reply") { game.game.moves.count == 2 }
        app.computerResigns = true
        game.board.play(Self.move("g1f3"))
        try await until("the end") { game.isOver }
        #expect(game.game.outcome == Outcome(.white, .resignation))
        await app.finishKeeping()
        #expect(try await app.database?.setting("resigns")?.bool == true)
    }

    @Test func theChosenStyleAndOpeningAreInTheRecord() async throws {
        let app = await helped()
        app.choice.style = .solid
        app.choice.opening = ["e2e4", "e7e5"].map(Self.move)
        let game = try await start(app)
        #expect(game.record.computer?.style == "solid" && game.record.computer?.opening == ["e2e4", "e7e5"])
        let player = EngineLoaders().opponent(for: game.record) as? MaiaPlayer
        #expect(player?.style == .solid && player?.opening.count == 2 && player?.setting == 1067)
    }

    @Test func aDamagedFileIsKeptAndTheAppGoesOn() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = await app()
        let file = try #require(try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first { $0.pathExtension == "sqlite" })
        for end in ["-wal", "-shm"] { try? FileManager.default.removeItem(at: URL(filePath: file.path + end)) }
        try Data(repeating: 7, count: 9000).write(to: file)
        let app = await app()
        guard case .failed(.damaged) = app.library else { Issue.record("\(app.library)"); return }
        await app.replaceDamaged(withCopy: false)
        #expect(app.database != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count > 1) // the damaged one is still there
    }
}

@MainActor @Suite struct TypedMoveTests {
    static func typed(_ text: String, _ fen: String? = nil) throws -> String? {
        GameModel.move(text, in: try fen.map { try Position(fen: $0) } ?? .start)?.uci
    }

    @Test func theUsualWaysToWriteAMove() throws {
        #expect(try Self.typed("e4") == "e2e4")
        #expect(try Self.typed("Nf3") == "g1f3")
        #expect(try Self.typed("nf3") == "g1f3")
        #expect(try Self.typed("g1f3") == "g1f3")
        #expect(try Self.typed("Nf6") == nil && Self.typed("") == nil && Self.typed("x") == nil)
    }

    @Test func onlyWhoeverMayMoveCanType() throws {
        let board = BoardController()
        var played: [String] = []
        board.onPlay = { played.append($0.uci) }
        board.movers = []
        #expect(!GameModel.play(typed: "e4", on: board))
        board.movers = [.black]
        #expect(!GameModel.play(typed: "e4", on: board))
        board.movers = [.white]
        #expect(!GameModel.play(typed: "e5", on: board) && played.isEmpty)
        #expect(GameModel.play(typed: "e4", on: board) && played == ["e2e4"])
    }

    @Test func castlingPromotionAndCaptures() throws {
        let castle = "4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1"
        #expect(try Self.typed("O-O", castle) == "e1g1" && Self.typed("0-0-0", castle) == "e1c1" && Self.typed("oo", castle) == "e1g1")
        let promote = "3rk3/2P5/8/8/8/8/8/4K3 w - - 0 1"
        #expect(try Self.typed("cxd8=Q", promote) == "c7d8q" && Self.typed("c8n", promote) == "c7c8n")
    }

    /// `bc4` can be the bishop's move or the pawn's. Then the capital decides.
    @Test func aBishopIsNoPawn() throws {
        let both = "4k3/8/8/8/2p5/1P6/4B3/4K3 w - - 0 1"
        #expect(try Self.typed("Bxc4", both) == "e2c4" && Self.typed("bxc4", both) == "b3c4")
    }
}
