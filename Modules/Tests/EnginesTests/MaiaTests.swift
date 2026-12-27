import ChessCore
import CoreML
@testable import Engines
import Foundation
import Testing

/// The converted model in Vendor/ (Scripts/maia/convert.py), compiled once for all tests.
enum TestModel {
    static let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let package = folder.appending(path: "Vendor/maia/Maia3.mlpackage")
    static let isThere = FileManager.default.fileExists(atPath: package.path)
    static let maia = Task {
        let compiled = try await MLModel.compileModel(at: package)
        // Core ML leaves the compiled copy, about 44 MB, in the temporary folder. Once loaded it isn't needed.
        defer { try? FileManager.default.removeItem(at: compiled) }
        return try await Maia(contentsOf: compiled)
    }

    static func fixture(_ name: String, _ type: String) throws -> Data {
        try Data(contentsOf: Bundle.module.url(forResource: name, withExtension: type, subdirectory: "Fixtures")!)
    }

    static func game(_ moves: some StringProtocol, start: Position = .start) throws -> Game {
        var game = Game(start: start)
        for move in moves.split(separator: " ") { try game.play(#require(Move(uci: move))) }
        return game
    }
}

@Suite struct MaiaTests {
    struct Answer: Decodable { let start, moves: String; let ratings: [Int]; let chances: [String: Double] }

    /// 150 positions answered by the original weights in PyTorch (Scripts/maia/fixtures.py). Half precision may
    /// shift a chance by about a point in a hundred.
    @Test(.enabled(if: TestModel.isThere, "Convert the weights first: Scripts/maia/convert.py"))
    func answersLikeTheOriginal() async throws {
        let answers = try JSONDecoder().decode([Answer].self, from: TestModel.fixture("answers", "json"))
        let maia = try await TestModel.maia.value
        var same = 0, worst = 0.0
        for answer in answers {
            let game = try TestModel.game(answer.moves, start: Position(fen: answer.start))
            let chances = try await maia.chances(in: game, player: answer.ratings[0], opponent: answer.ratings[1])
            try #require(Set(chances.map(\.move.uci)) == Set(answer.chances.keys))
            #expect(abs(chances.reduce(0) { $0 + $1.chance } - 1) < 1e-9)
            for entry in chances { worst = max(worst, abs(entry.chance - answer.chances[entry.move.uci]!)) }
            let best = chances.max { $0.chance < $1.chance }!.move.uci
            if answer.chances[best]! > answer.chances.values.max()! - 1e-6 { same += 1 }
        }
        print("Maia-3: same first choice in \(same) of \(answers.count), largest difference \(worst)")
        #expect(answers.count == 150)
        #expect(same >= 147)
        #expect(worst < 0.015)
    }

    /// A review gives the positions themselves, because an imported game may play on where the rules would stop.
    @Test(.enabled(if: TestModel.isThere)) func answersTheSameFromAListOfPositions() async throws {
        let maia = try await TestModel.maia.value
        let game = try TestModel.game("e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1")
        let positions = game.moves.reduce(into: [game.start]) { $0.append($0.last!.applying($1)) }
        let listed = try await maia.chances(after: positions, player: 1230, opponent: 1080)
        #expect(try await maia.chances(in: game, player: 1230, opponent: 1080) == listed)
    }

    @Test func aMissingModelIsAnErrorAndNotACrash() async {
        await #expect(throws: (any Error).self) { _ = try await Maia(contentsOf: URL(filePath: "/nowhere/Maia3.mlmodelc")) }
    }
}
