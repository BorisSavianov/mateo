import BoardUI
import ChessCore
import Foundation
import GameSession
import Review
import Storage
import Testing
@testable import MateoTest

private let isWanted = ProcessInfo.processInfo.environment["MATEO_MEASURE_ENGINES"] != nil

/// The limits of the opponents, the hints and the best lines, and the memory around them (performance strategy).
/// Run by hand on a quiet device with a release build, like `ReviewEngineTests`, with
/// TEST_RUNNER_MATEO_MEASURE_ENGINES=1. Each line that starts with `M|` is a figure to keep.
@MainActor @Suite(.serialized, .enabled(if: isWanted)) struct EngineMeasureTests {
    private static let positions = [
        "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
        "r2q1rk1/ppp2ppp/2npbn2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 w - - 0 8",
        "2r3k1/pp3ppp/4p3/3pP3/3P4/1P3N2/P4PPP/2R3K1 w - - 0 22",
        "8/5pk1/6p1/3P4/4K3/6P1/5P2/8 w - - 0 45",
        "r3k2r/pppq1ppp/2npbn2/2b1p3/2B1P3/2NPBN2/PPPQ1PPP/R3K2R w KQkq - 6 8",
    ]

    private func measure(_ name: String, target: Double, limit: Double, _ work: (Position) async throws -> Void) async throws {
        var times: [Double] = []
        for _ in 0..<4 {
            for fen in Self.positions {
                let position = try Position(fen: fen), start = ContinuousClock.now
                try await work(position)
                times.append(Double((ContinuousClock.now - start) / .milliseconds(1)))
            }
        }
        times.sort()
        let most = times[Int(Double(times.count) * 0.95) - 1]
        print("M|\(name), ms, middle and 95 of 100|\(Int(times[times.count / 2])) \(Int(most))|\(Int(target)) \(Int(limit))")
        #expect(most <= limit, "\(name)")
    }

    private func ask(_ style: String, _ loaders: EngineLoaders, _ position: Position, stockfish: Bool = false) async throws {
        let computer = stockfish ? ComputerPlayer.stockfish : ComputerPlayer(setting: 1230, label: 1150, style: style, pace: "instant")
        let record = GameRecord.againstComputer(begun: .now, clock: nil, human: position.sideToMove.opposite, computer: computer)
        _ = try await loaders.opponent(for: record).reply(to: ReplyRequest(id: record.id, log: "", game: Game(start: position), remaining: nil))
    }

    @Test func timesAndMemory() async throws {
        let folder = URL.temporaryDirectory.appending(path: "EngineMeasure-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"))
        await app.open()
        try await Task.sleep(for: .seconds(2))
        let empty = Measurement.memory
        print("M|memory, first screen MB|\(Int(empty))|100 150")
        let loaders = app.engines
        try await ask("natural", loaders, .start)
        try await Task.sleep(for: .seconds(1))
        print("M|memory, only Maia-3 MB|\(Int(Measurement.memory))|150 200")
        #expect(Measurement.memory <= 200)
        try await measure("natural reply", target: 20, limit: 100) { try await ask("natural", loaders, $0) }
        let started = ContinuousClock.now
        let stockfish = try await loaders.stockfish.stockfish()
        print("M|Stockfish ready, ms|\(Int((ContinuousClock.now - started) / .milliseconds(1)))")
        try await measure("hint", target: 400, limit: 800) { _ = try await stockfish.hintLine(in: $0) }
        // Ten moves in, before which the computer says no without a search.
        var game = Game(start: .start)
        for word in ("e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c2c3 g8f6 d2d3 d7d6 e1g1 e8g8 f1e1 a7a6 a2a4 c5a7 h2h3 h7h6 b1d2 f8e8")
            .split(separator: " ") { try game.play(Move(uci: String(word))!) }
        try await measure("draw offer", target: 200, limit: 400) { _ in _ = try await stockfish.acceptsDraw(in: game, for: .black) }
        try await measure("three best lines", target: 1_000, limit: 2_000) {
            _ = try await app.judge($0, nodes: EngineLines.nodes, count: EngineLines.count)
        }
        print("M|memory, both engines, one search MB|\(Int(Measurement.memory))|400 450")
        #expect(Measurement.memory <= 450)
        try await measure("tricky reply", target: 100, limit: 200) { try await ask("tricky", loaders, $0) }
        print("M|memory, both engines after the tricky style MB|\(Int(Measurement.memory))|400 450")
        #expect(Measurement.memory <= 450)
        try await measure("Stockfish as an opponent", target: 3_000, limit: 5_000) { try await ask("", loaders, $0, stockfish: true) }
        await loaders.release()
        try await Task.sleep(for: .seconds(2))
        print("M|memory, 2 s after leaving MB|\(Int(Measurement.memory))|200 250")
        #expect(Measurement.memory <= 250)
    }

    /// The search behind "What's the plan?" where a review has kept none (docs/experiments/learn/gate.md).
    @Test func aReading() async throws {
        let folder = URL.temporaryDirectory.appending(path: "EngineMeasure-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"))
        await app.open()
        _ = try await app.engines.stockfish.stockfish()
        try await measure("reading", target: 4_000, limit: 8_000) { position in
            _ = Reading(position, lines: try await app.judge(position, nodes: 3_000_000, count: 3))
        }
        await app.engines.release()
    }
}
