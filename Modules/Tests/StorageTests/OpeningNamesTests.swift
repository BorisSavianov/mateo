import ChessCore
import Foundation
import Storage
import Testing

/// The names in the app's own file. The lines come from the list itself, played out by python-chess.
@Suite struct OpeningNamesTests {
    let names: OpeningNames

    init() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../..")
        names = try OpeningNames(contentsOf: root.appending(path: "App/Collection.sqlite").standardizedFileURL)
    }

    static func game(_ moves: some StringProtocol) throws -> Game {
        var game = Game()
        for move in moves.split(separator: " ") { try game.play(Move(uci: move)!) }
        return game
    }

    @Test func fourHundredLinesHaveTheirNames() throws {
        let file = try #require(Bundle.module.url(forResource: "openings", withExtension: "json", subdirectory: "Fixtures"))
        let lines = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: file))
        #expect(lines.count == 400)
        for line in lines {
            let found = try names.name(of: Self.game(line[0]))
            #expect(found == Opening(code: line[1], name: line[2]), "\(line)")
        }
    }

    /// For the choice of an opening to practise: every line can be played and leads to its own name.
    @Test func everyLineCanBePlayedAndHasItsName() throws {
        let all = try names.all()
        #expect(all.count == 3865)
        for line in all {
            #expect(!line.moves.isEmpty)
            #expect(try names.name(of: Self.game(line.moves.map(\.uci).joined(separator: " "))) == line.opening)
        }
        #expect(all.first { $0.opening.name == "Italian Game" }?.moves.map(\.uci) == ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4"])
    }

    /// A review calls a move an opening move while the positions it reaches are in the list.
    @Test func saysWhetherAPositionIsInTheList() throws {
        #expect(try names.contains(Self.game("e2e4 e7e5 g1f3 b8c6 f1b5").position))
        #expect(try !names.contains(Self.game("a2a3 h7h6 a3a4 h6h5 a4a5 h5h4 a5a6 h4h3").position))
    }

    @Test func theLastKnownNameStays() throws {
        #expect(try names.name(of: Self.game("e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 a2a3 a7a6 h2h3"))?.name == "Italian Game: Two Knights Defense")
        #expect(try names.name(of: Game()) == nil)
    }

    @Test func anotherOrderOfMovesFindsTheSameName() throws {
        #expect(try names.name(of: Self.game("c2c4 e7e6 d2d4 d7d5"))?.name == names.name(of: Self.game("d2d4 d7d5 c2c4 e7e6"))?.name)
    }

    @Test func aGameFromAnotherPositionHasNoOpening() throws {
        var game = Game(start: try Position(fen: "rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2"))
        try game.play(Move(uci: "d2d4")!)
        #expect(try names.name(of: game) == nil)
    }
}
