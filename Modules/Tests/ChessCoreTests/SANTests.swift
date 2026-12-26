import ChessCore
import Foundation
import Testing

@Suite struct SANTests {
    static func uci(_ san: String, _ fen: String? = nil) throws -> String? {
        let position = try fen.map { try Position(fen: $0) } ?? .start
        return position.move(san: san)?.uci
    }

    /// Every legal move of the reference positions, written by python-chess, is read back.
    @Test func readsEveryMoveTheReferenceWrites() throws {
        struct Fixture: Decodable { let fen: String; let moves: [String] }
        let url = Bundle.module.url(forResource: "positions", withExtension: "json", subdirectory: "Fixtures")!
        let fixtures = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: url))
        var read = 0
        for fixture in fixtures {
            let position = try Position(fen: fixture.fen)
            for entry in fixture.moves {
                let words = entry.split(separator: " ")
                try #require(position.move(san: words[1])?.uci == String(words[0]), "\(words[1]) in \(fixture.fen)")
                read += 1
            }
        }
        #expect(read > 10_000)
    }

    @Test(arguments: ["0-0", "o-o", "O-O", "O-O+", "0-0#", "O-O!?"])
    func castlingHasSeveralSpellings(san: String) throws {
        #expect(try Self.uci(san, "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1") == "e1g1")
    }

    @Test func longCastlingWithZeros() throws {
        #expect(try Self.uci("0-0-0", "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1") == "e8c8")
    }

    @Test func otherSpellingsThatAreStillOneMove() throws {
        #expect(try Self.uci("e2e4") == "e2e4")
        #expect(try Self.uci("e2-e4") == "e2e4")
        #expect(try Self.uci("Ng1f3") == "g1f3")
        #expect(try Self.uci("Ngf3") == "g1f3")
        #expect(try Self.uci("Nf3+?!") == "g1f3")
        #expect(try Self.uci("e8Q", "8/4P2k/8/8/8/8/8/4K3 w - - 0 1") == "e7e8q")
        #expect(try Self.uci("e8=n", "8/4P2k/8/8/8/8/8/4K3 w - - 0 1") == "e7e8n")
    }

    @Test(arguments: ["", "e5", "Ke2", "Nd5", "e2e5", "O-O", "xx", "e9", "i4", "Pe4", "--", "Z0", "e4e4e4", "N", "=Q",
                      "e8=Q", "éé", "Nf3Nf3", "0-1", "Nf3+++++++++++++++abc"])
    func refusesWhatIsNotALegalMove(san: String) throws {
        #expect(try Self.uci(san) == nil)
    }

    @Test func refusesAnAmbiguousMoveAndAMissingPromotion() throws {
        #expect(try Self.uci("Rd1", "4k3/8/8/8/8/8/4K3/R6R w - - 0 1") == nil)
        #expect(try Self.uci("e8", "8/4P2k/8/8/8/8/8/4K3 w - - 0 1") == nil)
        #expect(try Self.uci("e8=K", "8/4P2k/8/8/8/8/8/4K3 w - - 0 1") == nil)
    }
}
