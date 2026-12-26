import BoardUI
import ChessCore
import Testing

/// Each piece keeps its identity while it moves, so the board can slide it.
@Suite struct PieceTokensTests {
    static func play(_ uci: String, from fen: String? = nil) throws -> (before: PieceTokens, after: PieceTokens) {
        let position = try fen.map { try Position(fen: $0) } ?? .start
        let before = PieceTokens(position)
        var after = before
        after.apply(Move(uci: uci)!, in: position)
        return (before, after)
    }

    static func id(_ tokens: PieceTokens, _ square: String) -> Int? {
        tokens.all.first { $0.square == Square(square)! }?.id
    }

    @Test func thirtyTwoDifferentPieces() {
        let tokens = PieceTokens(.start)
        #expect(tokens.all.count == 32)
        #expect(Set(tokens.all.map(\.id)).count == 32)
    }

    @Test func aMoveKeepsTheIdentity() throws {
        let (before, after) = try Self.play("e2e4")
        #expect(Self.id(after, "e4") == Self.id(before, "e2"))
        #expect(Self.id(after, "e2") == nil && after.all.count == 32)
    }

    @Test func aCaptureRemovesTheVictim() throws {
        let (before, after) = try Self.play("e4d5", from: "4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1")
        #expect(Self.id(after, "d5") == Self.id(before, "e4"))
        #expect(after.all.count == before.all.count - 1)
    }

    @Test func enPassantRemovesThePassedPawn() throws {
        let (before, after) = try Self.play("e5d6", from: "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
        #expect(Self.id(after, "d6") == Self.id(before, "e5"))
        #expect(Self.id(after, "d5") == nil && after.all.count == 3)
    }

    @Test func castlingMovesKingAndRook() throws {
        let (before, after) = try Self.play("e1c1", from: "4k3/8/8/8/8/8/8/R3K3 w Q - 0 1")
        #expect(Self.id(after, "c1") == Self.id(before, "e1"))
        #expect(Self.id(after, "d1") == Self.id(before, "a1"))
    }

    @Test func promotionKeepsTheIdentityAndChangesThePiece() throws {
        let (before, after) = try Self.play("a7a8n", from: "4k3/P7/8/8/8/8/8/4K3 w - - 0 1")
        #expect(Self.id(after, "a8") == Self.id(before, "a7"))
        #expect(after.all.first { $0.square == Square("a8") }?.piece == Piece(side: .white, kind: .knight))
    }

    @Test func aNewPositionMeansNewIdentities() {
        var tokens = PieceTokens(.start)
        let old = Set(tokens.all.map(\.id))
        tokens.reset(.start)
        #expect(old.isDisjoint(with: tokens.all.map(\.id)))
    }
}
