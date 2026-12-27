import ChessCore
import Foundation
import Scanning
import Testing
@testable import MateoTest

private let isWanted = ProcessInfo.processInfo.environment["MATEO_MEASURE_SCAN"] != nil

/// Downloads the real model (23 MB, from its author's page), as the app does once you agree, and reads a picture of
/// Mateo's own board with it. Run by hand on the iPhone with TEST_RUNNER_MATEO_MEASURE_SCAN=1.
@MainActor @Suite(.enabled(if: isWanted)) struct ScanMeasureTests {
    @Test func downloadsAndReads() async throws {
        let folder = URL.temporaryDirectory.appending(path: "Scan-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ScanModelStore(folder: folder), clock = ContinuousClock()
        print("M|download and prepare the scanning model|\(try await clock.measure { try await store.fetch { _ in } })")
        let tools = ScanTools.live(store), file = try #require(Bundle(for: Marker.self).url(forResource: "board", withExtension: "png"))
        let picture = try #require(ScanPicture(contentsOf: file))
        var reading: BoardReading?
        // The first as if you'd pressed the button at once, before the model is ready.
        for name in ["first", "second", "third"] {
            let time = try await clock.measure { reading = try await tools.read(picture) }
            print("M|read a photo, \(name)|\(time)")
            #expect(time < .seconds(5))
        }
        let wanted = try Position(fen: "r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4"), pieces = try #require(reading).pieces
        let wrong = Square.all.filter { pieces[$0] != wanted.piece(on: $0) }
        print("M|wrong squares|\(wrong.map(\.name))")
        #expect(wrong.count <= 3)
    }

    private final class Marker {}
}
