import BoardUI
import ChessCore
import Foundation
import Testing

@Suite struct WordingTests {
    static func spoken(_ uci: String, _ fen: String? = nil) throws -> String {
        let position = try fen.map { try Position(fen: $0) } ?? .start
        return BoardWording.move(Move(uci: uci)!, in: position)
    }

    @Test func moves() throws {
        #expect(try Self.spoken("g1f3") == "Knight to f3")
        #expect(try Self.spoken("e4d5", "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1") == "Pawn takes d5")
        #expect(try Self.spoken("e1g1", "4k3/8/8/8/8/8/8/4K2R w K - 0 1") == "Castles kingside")
        #expect(try Self.spoken("e1c1", "4k3/8/8/8/8/8/8/R3K3 w Q - 0 1") == "Castles queenside")
        #expect(try Self.spoken("a1a8", "4k3/8/8/8/8/8/8/R3K3 w - - 0 1") == "Rook to a8, check")
        #expect(try Self.spoken("a7a8q", "4k3/P7/8/8/8/8/8/4K3 w - - 0 1") == "Pawn to a8, queen, check")
        #expect(try Self.spoken("a1a8", "6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1") == "Rook to a8, checkmate")
    }

    @Test func squares() {
        #expect(BoardWording.square(Square("e5")!, Piece(side: .white, kind: .knight)) == "e5, white knight")
        #expect(BoardWording.square(Square("a7")!, Piece(side: .black, kind: .pawn)) == "a7, black pawn")
        #expect(BoardWording.square(Square("d4")!, nil) == "d4, empty")
    }
}
