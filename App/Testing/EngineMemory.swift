#if MATEO_TEST
import ChessCore
import Engines
import Foundation

/// Opens and closes Stockfish ten times, started with -engine-memory, and prints the memory the system counts
/// against the app each time. -searches 4 sets how many run side by side; -keep-memory turns the remedy off.
@MainActor
enum EngineMemory {
    static var wanted: Bool { ProcessInfo.processInfo.arguments.contains("-engine-memory") }

    static func run() async {
        let keep = ProcessInfo.processInfo.arguments.contains("-keep-memory")
        let searches = max(1, UserDefaults.standard.integer(forKey: "searches"))
        Stockfish.setGivesMemoryBack(!keep)
        let positions = [
            "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
            "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
            "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
        ].compactMap { try? Position(fen: $0) }
        print("M|engine, remedy|\(keep ? "off" : "on"), \(searches) searches")
        try? await Task.sleep(for: .seconds(3))
        print("M|engine, before MB|\(number(Measurement.memory))")
        guard let network = Bundle.main.url(forResource: "nn-1a298aa575a0", withExtension: "nnue") else { return finish("no network") }
        for cycle in 1...10 {
            do {
                let start = ContinuousClock.now
                let engine = try await Stockfish(network: network, searches: searches)
                let ready = ContinuousClock.now - start
                await withTaskGroup { group in
                    for index in 0..<max(searches, positions.count) {
                        let position = positions[index % positions.count]
                        group.addTask { _ = try? await engine.search(position, nodes: 500_000, priority: .background) }
                    }
                }
                let open = Measurement.memory
                await engine.close()
                try? await Task.sleep(for: .seconds(2))
                print("M|engine, cycle \(cycle) open MB|\(number(open))")
                print("M|engine, cycle \(cycle) closed MB|\(number(Measurement.memory))")
                print("M|engine, cycle \(cycle) ready ms|\(number(Double(ready.components.attoseconds) / 1e15 + Double(ready.components.seconds) * 1000))")
            } catch {
                return finish("\(error)")
            }
        }
        finish("ran ten times")
    }

    private static func number(_ value: Double) -> String { String(format: "%.1f", value) }

    private static func finish(_ result: String) {
        print("M|engine, result|\(result)")
        print("M|done|")
        fflush(stdout)
        exit(0)
    }
}
#endif
