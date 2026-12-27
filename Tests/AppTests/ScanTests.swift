import ChessCore
import CoreGraphics
import Foundation
import Scanning
import Testing
@testable import MateoTest

/// Scanning without a camera and without the internet: what each answer leads to.
@MainActor @Suite struct ScanTests {
    final class Pretend: ScanCamera {
        var answer = ScanCameraState.ready, runs = false, fails = false
        func start() async -> ScanCameraState { runs = answer == .ready; return answer }
        func stop() { runs = false }
        func take() async throws -> ScanPicture {
            if fails { throw ScanProblem.noModel }
            return ScanPicture(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!.makeImage()!)
        }
    }

    /// What the pretend tools do, and what was asked of them.
    final class Answers {
        var installed = false, download: Result<Void, any Error> = .success(()), reading: BoardReading?, waits = false
    }

    static let ending = BoardReading(pieces: [Square("e1")!: Piece(side: .white, kind: .king), Square("h1")!: Piece(side: .white, kind: .rook),
                                              Square("e8")!: Piece(side: .black, kind: .king)], doubtful: [Square("h1")!])
    let camera = Pretend(), answers = Answers()

    func scan() -> ScanModel {
        let answers = answers
        return ScanModel(tools: ScanTools(
            isInstalled: { answers.installed },
            fetch: { progress in
                progress(0.5)
                if answers.waits { try await Task.sleep(for: .seconds(60)) }
                try answers.download.get()
                answers.installed = true
            },
            read: { _ in answers.reading }), camera: camera)
    }

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func asksBeforeTheFirstDownload() async throws {
        let scan = scan()
        await scan.open()
        #expect(scan.stage == .offer && !camera.runs && !answers.installed)
        scan.download()
        try await until("the camera") { scan.stage == .camera }
        #expect(camera.runs)
        // The next time it goes straight to the camera.
        let next = self.scan()
        await next.open()
        #expect(next.stage == .camera)
    }

    @Test func aStoppedDownloadCanBeTriedAgain() async throws {
        answers.download = .failure(URLError(.notConnectedToInternet))
        let scan = scan()
        await scan.open()
        scan.download()
        try await until("it stops") { scan.stage == .stopped }
        answers.download = .success(())
        scan.download()
        try await until("the camera") { scan.stage == .camera }
    }

    @Test func closingStopsTheDownload() async throws {
        answers.waits = true
        let scan = scan()
        await scan.open()
        scan.download()
        try await until("it runs") { if case .downloading = scan.stage { true } else { false } }
        scan.close()
        try await Task.sleep(for: .milliseconds(100))
        #expect(!answers.installed && !camera.runs)
    }

    @Test(arguments: [(ScanCameraState.refused, ScanModel.Stage.refused), (.missing, .broken)])
    func withoutACamera(_ state: ScanCameraState, _ stage: ScanModel.Stage) async {
        answers.installed = true
        camera.answer = state
        let scan = scan()
        await scan.open()
        #expect(scan.stage == stage)
    }

    @Test func aPhotoWithoutABoard() async throws {
        answers.installed = true
        let scan = scan()
        await scan.open()
        await scan.take()
        #expect(scan.stage == .noBoard && scan.board == nil)
        answers.reading = Self.ending
        await scan.take()
        #expect(scan.board != nil)
    }

    @Test func aFailedPhotoSaysSo() async {
        answers.installed = true
        camera.fails = true
        let scan = scan()
        await scan.open()
        await scan.take()
        #expect(scan.stage == .broken)
    }

    @Test func thePositionIsYoursToCorrect() async throws {
        answers.installed = true
        answers.reading = Self.ending
        let scan = scan()
        await scan.open()
        await scan.take()
        #expect(!camera.runs) // nothing is filmed while you correct
        let board = try #require(scan.board)
        let setup = try #require(board.setup)
        #expect(setup.photo != nil && setup.doubtful == [Square("h1")!])
        #expect(setup.canCastle("K") && setup.castling.contains("K"))
        // A square you've changed isn't doubtful any more.
        board.setup?.chosen = Piece(side: .white, kind: .queen)
        board.setup?.press(Square("h1")!)
        #expect(board.setup?.doubtful == [])
        board.setup?.sideToMove = .black
        board.finishSetup()
        #expect(board.setup == nil && board.position.fen == "4k3/8/8/8/8/8/8/4K2Q b - - 0 1")
    }

    @Test func turnsAQuarter() throws {
        var setup = Setup(scanned: Self.ending, photo: nil)
        setup.turn()
        #expect(setup.pieces[Square("a4")!]?.kind == .king && setup.doubtful == [Square("a1")!])
        for _ in 0..<3 { setup.turn() }
        #expect(setup.pieces == Self.ending.pieces)
    }

    @Test func aGameGoesOnFromThePosition() async throws {
        let app = AppModel(folder: .temporaryDirectory.appending(path: "ScanTests-\(UUID().uuidString)"), keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"),
                           opponent: { _, _ in ScriptedOpponent("e8d7") })
        await app.open()
        app.pace = .instant
        app.choice.side = .white
        app.choice.opening = [Move(uci: "e2e4")!]
        let position = try Position(fen: "4k3/8/8/8/8/8/8/4K2R w K - 0 1")
        app.chooseNewGame(from: position)
        try await until("New game opens") { app.place == .newGame }
        #expect(app.newGameStart == position)
        app.startGame()
        let game = try #require(app.game)
        #expect(game.game.start == position && app.newGameStart == nil)
        #expect(game.record.computer?.opening == nil) // openings begin at the first move
        game.board.play(Move(uci: "e1g1")!)
        try await until("the reply") { game.game.moves.count == 2 }
        // The next one begins as usual.
        app.chooseNewGame()
        try await until("New game opens") { app.place == .newGame }
        #expect(app.newGameStart == nil)
    }
}
