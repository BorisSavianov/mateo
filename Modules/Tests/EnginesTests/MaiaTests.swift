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

    @Test func aMissingModelIsAnErrorAndNotACrash() async {
        await #expect(throws: (any Error).self) { _ = try await Maia(contentsOf: URL(filePath: "/nowhere/Maia3.mlmodelc")) }
    }
}
