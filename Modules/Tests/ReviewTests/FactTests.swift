import ChessCore
import Testing

@testable import Review

/// What is true on the board, seen from the side to move.
@Suite struct FactTests {
    private func facts(_ fen: String) throws -> [Fact] { Fact.all(in: try Position(fen: fen)) }

    private func has(_ list: [Fact], _ kind: Fact.Kind, _ square: String, _ side: Side = .white) -> Bool {
        list.contains(Fact(kind: kind, side: side, square: Square(square)!))
    }

    @Test func atTheStartOnlyTheUndevelopedPiecesStandOut() {
        let list = Fact.all(in: .start)
        #expect(list.allSatisfy { $0.kind == .idle })
        #expect(list.map(\.square.name) == ["a1", "b1", "c1", "d1", "f1", "g1", "h1"])
    }

    @Test func aPieceWithNowhereSafeIsIdle() throws {
        #expect(has(try facts("4k3/8/8/8/p7/3p4/8/N3K3 w - - 0 1"), .idle, "a1"))
    }

    @Test func openAndHalfOpenFiles() throws {
        let list = try facts("r3k3/1pp5/8/8/8/8/1P1P4/R3K3 w - - 0 1")
        #expect(has(list, .openFile, "a1") && has(list, .halfOpenFile, "c1"))
        #expect(!list.contains { ($0.kind == .openFile || $0.kind == .halfOpenFile) && ["b1", "d1"].contains($0.square.name) })
    }

    @Test func passedAndIsolatedPawns() throws {
        let list = try facts("4k3/7p/8/1P6/8/8/P6P/4K3 w - - 0 1")
        #expect(list.filter { $0.kind == .passedPawn }.map(\.square.name) == ["a2", "b5"])
        #expect(has(list, .isolatedPawn, "h2") && has(list, .isolatedPawn, "h7", .black))
    }

    @Test func doubledPawns() throws {
        #expect(has(try facts("4k3/8/8/8/8/2P5/2P5/4K3 w - - 0 1"), .doubledPawn, "c3"))
    }

    @Test func anOutpostNoPawnCanReach() throws {
        let list = try facts("4k3/1p4p1/8/8/4P3/5N2/8/4K3 w - - 0 1")
        #expect(list.filter { $0.kind == .outpost }.map(\.square.name) == ["d5"])
    }

    @Test func space() throws {
        #expect(has(try facts("4k3/8/8/2PPPP2/8/8/8/4K3 w - - 0 1"), .space, "c5"))
    }

    @Test func aBreakNeedsSupport() throws {
        #expect(has(try facts("4k3/8/8/3p4/8/1P6/2P1K3/8 w - - 0 1"), .pawnBreak, "c4"))
        #expect(!(try facts("4k3/8/8/3p4/8/8/2P1K3/8 w - - 0 1")).contains { $0.kind == .pawnBreak })
    }

    @Test func aKingShortOfCover() throws {
        #expect(has(try facts("6k1/5p2/8/7Q/8/8/1B3PPP/6K1 w - - 0 1"), .bareKing, "g8", .black))
        #expect(!(try facts("6k1/5ppp/8/7Q/8/8/1B3PPP/6K1 w - - 0 1")).contains { $0.kind == .bareKing })
    }

    @Test func pawnsBesideTheKingAreCoverToo() throws {
        #expect(!(try facts("8/5pkp/6p1/7Q/5N2/8/5PPP/6K1 w - - 0 1")).contains { $0.kind == .bareKing })
    }

    /// Active pieces alone are not space, and there is none to claim with an enemy pawn in your half.
    @Test func spaceNeedsPawnsForward() throws {
        #expect(!(try facts("4k3/8/8/8/1Q6/8/4P3/4K3 w - - 0 1")).contains { $0.kind == .space })
        #expect(!(try facts("4k3/8/8/2PPPP2/8/3p4/8/4K3 w - - 0 1")).contains { $0.kind == .space })
        // Pawn for pawn as far forward as theirs.
        #expect(!(try facts("4k3/8/8/3p4/1Q1P4/8/8/4K3 w - - 0 1")).contains { $0.kind == .space })
    }

    @Test func anEndgameKingAtHome() throws {
        #expect(has(try facts("8/4k3/8/8/8/8/4P3/4K3 w - - 0 1"), .homeKing, "e1"))
        #expect(!(try facts("3qk3/8/8/8/8/8/4P3/3QK3 w - - 0 1")).contains { $0.kind == .homeKing })
    }

    @Test func theBishopPair() throws {
        #expect(has(try facts("4kbn1/8/8/8/8/8/8/2B1KB2 w - - 0 1"), .bishopPair, "c1"))
    }

    @Test func blackIsSeenTheSameWay() throws {
        #expect(has(try facts("8/2p1k3/1p6/8/3P4/8/8/4K3 b - - 0 1"), .pawnBreak, "c5", .black))
    }
}
