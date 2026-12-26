import ChessCore
import Foundation
import Testing
@testable import Engines

private let networkFile = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Vendor/downloads/\(Stockfish.networkName)")

/// Stockfish 19 inside the app, and the rules that keep it from closing the app.
/// `Scripts/fetch-dependencies.sh` fetches its network.
@Suite(.serialized, .enabled(if: FileManager.default.fileExists(atPath: networkFile.path))) struct StockfishTests {
    static let network = networkFile
    static let isThere = FileManager.default.fileExists(atPath: networkFile.path)

    /// A copy of the network that a test may damage.
    private func copy(changedBy change: (FileHandle) throws -> Void) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).nnue")
        try FileManager.default.copyItem(at: Self.network, to: url)
        let file = try FileHandle(forUpdating: url)
        try change(file)
        try file.close()
        return url
    }

    @Test func findsAMateInOne() async throws {
        let engine = try await Stockfish(network: Self.network)
        let position = try Position(fen: "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1")
        let result = try await engine.search(position, nodes: 20_000)
        #expect(result.best == Move(uci: "a1a8"))
        #expect(result.score == .mate(1))
        #expect(result.nodes >= 1)
        await engine.close()
    }

    @Test func refusesAMissingNetwork() async {
        let nowhere = URL.temporaryDirectory.appending(path: "no-such-network.nnue")
        await #expect(throws: EngineError.networkMissing) { _ = try await Stockfish(network: nowhere) }
    }

    @Test func refusesAShortenedNetwork() async throws {
        let url = try copy { try $0.truncate(atOffset: 1_000_000) }
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: EngineError.networkAltered) { _ = try await Stockfish(network: url) }
    }

    @Test func refusesANetworkWithFourChangedBytes() async throws {
        // Stockfish itself doesn't notice these.
        let url = try copy {
            try $0.seek(toOffset: 50_000_000)
            try $0.write(contentsOf: Data([1, 2, 3, 4]))
        }
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: EngineError.networkAltered) { _ = try await Stockfish(network: url) }
    }

    @Test func neverSearchesAPositionStockfishRefuses() async throws {
        let engine = try await Stockfish(network: Self.network)
        // Two white kings: ChessCore can't make such a position, so this goes in below it.
        await #expect(throws: EngineError.refused) { _ = try await engine.search(fen: "4k3/8/8/8/8/8/8/3KK3 w - - 0 1", nodes: 1_000) }
        let result = try await engine.search(.start, nodes: 1_000)
        #expect(Position.start.legalMoves().contains(result.best))
        await engine.close()
    }

    @Test func doesNotSearchAFinishedPosition() async throws {
        let engine = try await Stockfish(network: Self.network)
        let mated = try Position(fen: "R5k1/5ppp/8/8/8/8/8/6K1 b - - 1 1")
        await #expect(throws: EngineError.noMove) { _ = try await engine.search(mated, nodes: 1_000) }
        await engine.close()
    }

    @Test func stopsALongSearch() async throws {
        let engine = try await Stockfish(network: Self.network)
        let search = Task { try await engine.search(.start, nodes: 2_000_000_000) }
        try await Task.sleep(for: .milliseconds(200))
        let asked = ContinuousClock.now
        await engine.stop()
        let result = try await search.value
        #expect(ContinuousClock.now - asked < .seconds(1))
        #expect(Position.start.legalMoves().contains(result.best))
        await engine.close()
    }

    @Test func closingWaitsForSearchesAndRefusesNewOnes() async throws {
        let engine = try await Stockfish(network: Self.network, searches: 2)
        let searches = (0..<4).map { _ in Task { try? await engine.search(.start, nodes: 200_000) } }
        try await Task.sleep(for: .milliseconds(20))
        await engine.close()
        for search in searches { _ = await search.value } // none hangs, whether it ran or was refused
        await #expect(throws: EngineError.closed) { _ = try await engine.search(.start, nodes: 1_000) }
    }

    @Test func opensAndClosesAgain() async throws {
        for _ in 0..<3 {
            let engine = try await Stockfish(network: Self.network)
            _ = try await engine.search(.start, nodes: 5_000)
            await engine.close()
        }
    }

    /// Megabytes the system counts against this process.
    private func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        _ = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return Double(info.phys_footprint) / 1_048_576
    }

    @Test func closingGivesTheMemoryBack() async throws {
        let before = footprint()
        let engine = try await Stockfish(network: Self.network, searches: 4)
        await withThrowingTaskGroup { group in
            for _ in 0..<4 { group.addTask { try await engine.search(.start, nodes: 200_000) } }
        }
        let open = footprint()
        await engine.close()
        let closed = footprint()
        #expect(open - before > 150, "open: \(Int(open - before)) MB more than before")
        #expect(closed - before < 80, "closed: \(Int(closed - before)) MB more than before")
    }
}
