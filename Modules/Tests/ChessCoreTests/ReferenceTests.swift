import ChessCore
import Foundation
import Testing

/// About 2,000 positions worked out by python-chess (Scripts/make-fixtures.py).
@Suite struct ReferenceTests {
    struct Fixture: Decodable {
        let fen: String
        let moves: [String]
        let check: Bool
        let dead: Bool
        let canWin: [Bool]
    }

    static let fixtures: [Fixture] = {
        let url = Bundle.module.url(forResource: "positions", withExtension: "json", subdirectory: "Fixtures")!
        return try! JSONDecoder().decode([Fixture].self, from: Data(contentsOf: url))
    }()

    @Test func everyLegalMoveAndItsNotationMatch() throws {
        #expect(Self.fixtures.count > 1900)
        for fixture in Self.fixtures {
            let position = try Position(fen: fixture.fen)
            let moves = position.legalMoves().map { "\($0.uci) \(position.san(for: $0))" }.sorted()
            try #require(moves == fixture.moves, "\(fixture.fen)")
        }
    }

    @Test func checkAndMaterialMatch() throws {
        for fixture in Self.fixtures {
            let position = try Position(fen: fixture.fen)
            #expect(position.isCheck == fixture.check, "\(fixture.fen)")
            #expect(position.isDeadByMaterial == fixture.dead, "\(fixture.fen)")
            #expect([position.canWin(.white), position.canWin(.black)] == fixture.canWin, "\(fixture.fen)")
        }
    }

    @Test func fenReadsAndWritesBack() throws {
        for fixture in Self.fixtures {
            #expect(try Position(fen: fixture.fen).fen == fixture.fen)
        }
    }
}
