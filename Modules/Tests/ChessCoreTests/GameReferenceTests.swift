import ChessCore
import Foundation
import Testing

/// 600 games judged by python-chess (Scripts/make-fixtures.py): where each ends, and why.
@Suite struct GameReferenceTests {
    struct Fixture: Decodable {
        let start: String
        let moves: String
        let end: String?
        /// Whether White made the last move.
        let mate: Bool
    }

    @Test func everyGameEndsWhereAndWhyExpected() throws {
        let url = Bundle.module.url(forResource: "games", withExtension: "json", subdirectory: "Fixtures")!
        let fixtures = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: url))
        let reasons: [String: EndReason] = ["checkmate": .checkmate, "stalemate": .stalemate, "material": .material,
                                            "repetition": .repetition, "fifty": .fifty]
        #expect(fixtures.count == 600)
        for fixture in fixtures {
            var game = Game(start: try Position(fen: fixture.start))
            for move in fixture.moves.split(separator: " ") {
                try #require(game.outcome == nil, "ended early: \(fixture.start) \(fixture.moves)")
                try game.play(try #require(Move(uci: move)))
            }
            let expected = fixture.end.map { end in
                Outcome(end == "checkmate" ? (fixture.mate ? .white : .black) : .draw, reasons[end]!)
            }
            try #require(game.outcome == expected, "\(fixture.start) \(fixture.moves)")
        }
    }
}
