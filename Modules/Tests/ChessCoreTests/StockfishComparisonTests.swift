#if os(macOS)
import ChessCore
import Foundation
import Testing

/// A second opinion: on 100,000 random positions, our legal moves must be exactly Stockfish 19's.
/// Stockfish is used by tests only. `Scripts/fetch-dependencies.sh` builds it.
@Suite struct StockfishComparisonTests {
    static let engine = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Vendor/stockfish")
    static let available = FileManager.default.isExecutableFile(atPath: engine.path)
    static let count = 100_000

    /// SplitMix64, so that a failure can be repeated.
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// Positions from random games, half of them begun where castling, en passant and promotion are near.
    static func positions() throws -> [Position] {
        let starts = [
            Position.start,
            try Position(fen: "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"),
            try Position(fen: "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1"),
            try Position(fen: "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8"),
            Position.start,
            try Position(fen: "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"),
        ]
        var random = Seeded(state: 20_261_226)
        var result: [Position] = []
        var game = 0
        while result.count < count {
            var position = starts[game % starts.count]
            game += 1
            for _ in 0..<160 where result.count < count {
                result.append(position)
                let moves = position.legalMoves()
                guard let move = moves.randomElement(using: &random) else { break }
                position = position.applying(move)
            }
        }
        return result
    }

    @Test(.enabled(if: available, "Run Scripts/fetch-dependencies.sh to build Stockfish"))
    func legalMovesMatchStockfish() throws {
        let positions = try Self.positions()
        let commands = positions.map { "position fen \($0.fen)\ngo perft 1\n" }.joined() + "quit\n"
        let input = FileManager.default.temporaryDirectory.appending(path: "mateo-perft-\(UUID().uuidString).txt")
        try commands.write(to: input, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: input) }

        let process = Process(), output = Pipe()
        process.executableURL = Self.engine
        process.standardInput = try FileHandle(forReadingFrom: input)
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()

        var answers: [[String]] = [], current: [String] = []
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            if line.hasPrefix("Nodes searched") {
                answers.append(current.sorted())
                current = []
            } else if let colon = line.firstIndex(of: ":"), Move(uci: line[..<colon]) != nil {
                current.append(String(line[..<colon]))
            }
        }
        try #require(answers.count == positions.count)
        for (position, expected) in zip(positions, answers) {
            try #require(position.legalMoves().map(\.uci).sorted() == expected, "\(position.fen)")
        }
    }
}
#endif
