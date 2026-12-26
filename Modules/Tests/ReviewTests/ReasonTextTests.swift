import ChessCore
import Testing

@testable import Review

@Suite struct ReasonTextTests {
    @Test(arguments: [
        ([PieceKind.knight], [PieceKind](), "a knight"),
        ([.pawn, .pawn], [], "two pawns"),
        ([.rook, .pawn], [], "a rook and a pawn"),
        ([.queen, .knight, .pawn], [], "a queen, a knight and a pawn"),
        ([.queen], [.rook], "a queen for a rook"),
        ([.rook], [.bishop], "the exchange"),
        ([.rook], [.knight], "the exchange"),
        ([], [], "material"),
    ])
    func namesTheMaterial(taken: [PieceKind], given: [PieceKind], words: String) {
        #expect(Reason.Material(taken: taken, given: given).words == words)
    }

    @Test(arguments: [
        (Reason.Claim.allowsMate(3), "Allows mate in 3."),
        (.missesMate(2), "Misses mate in 2."),
        (.forcesMate(4), "Forces mate in 4."),
        (.avoidsMate(1), "Avoids mate in 1."),
        (.loses(.init(taken: [.knight])), "Loses a knight."),
        (.misses(.init(taken: [.rook])), "Misses winning a rook."),
        (.wins(.init(taken: [.queen], given: [.rook])), "Wins a queen for a rook."),
        (.saves(.init()), "Saves material."),
    ])
    func sumsUpTheClaim(claim: Reason.Claim, sentence: String) throws {
        let reason = Reason(claim: claim, pattern: nil, position: .start,
                            line: Reason.Line(moves: [], counted: 0, balance: 0), other: nil, marks: [])
        #expect(reason.text.summary == sentence)
    }

    /// Each numbered point is about its numbered square.
    @Test(arguments: TacticTests.cases.filter { $0.pattern != nil })
    func everyPointNamesItsSquare(_ test: TacticTests.Case) throws {
        let position = try Position(fen: test.fen)
        let line = moves(test.line)
        let found = try #require(Tactic.find(in: position, line: line, behind: test.behind))
        let reason = Reason(claim: .misses(.init(taken: [.rook])), pattern: found.pattern, position: position,
                            line: Reason.Line(moves: line, counted: line.count, balance: 0), other: nil,
                            marks: found.marks)
        let points = reason.text.points
        try #require(points.count == found.marks.count)
        for (point, mark) in zip(points, found.marks) {
            #expect(point.contains(mark.square.name), "\(point)")
            #expect(point.hasSuffix("."), "\(point)")
        }
    }

    private func text(_ fen: String, _ move: String, before: Own, after: Own, best: String, reply: String) throws
        -> ReasonText {
        let position = try Position(fen: fen)
        let side = position.sideToMove
        let reason = Explain.slip(position, moves(move)[0], before: before.score(side), after: after.score(side),
                                  best: moves(best), reply: moves(reply))
        return try #require(reason).text
    }

    @Test func aFork() throws {
        let found = try text("r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", "e1e2", before: .points(500), after: .points(0),
                             best: "b5c7 e8d7 c7a8 d7c6", reply: "e8e7 e2e3")
        #expect(found.summary == "Misses winning a rook.")
        #expect(found.points == ["The knight on c7 makes a fork.", "It attacks the king on e8.",
                                 "It also attacks the rook on a8 and takes it next."])
    }

    @Test func aPieceLeftUnprotected() throws {
        let found = try text("4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1", "c3d5", before: .points(100), after: .points(-200),
                             best: "e1e2 e8e7", reply: "e6d5 e1e2")
        #expect(found.summary == "Loses a knight.")
        #expect(found.points == ["Nothing protects the knight on d5.", "The pawn on e6 can take it."])
    }

    @Test func capturesWithoutAName() throws {
        let found = try text("4k3/8/8/3n4/8/8/7P/4K3 w - - 0 1", "e1d2", before: .points(0), after: .points(-300),
                             best: "e1e2 e8e7", reply: "d5f6 d2c3 f6g4 c3b3 g4h2 b3a3")
        #expect(found.points == ["Nxh2 takes the pawn."])
    }

    /// Taken in passing, the pawn doesn't stand where the move ends, so the sentence says where it stood.
    @Test func aPawnTakenInPassing() throws {
        let found = try text("4k3/8/8/8/3p4/8/4P3/4K3 w - - 0 1", "e2e4", before: .points(0), after: .points(-200),
                             best: "e1d2 e8e7", reply: "d4e3 e1e2")
        #expect(found.points == ["dxe3 takes the pawn on e4."])
    }

    @Test func aProtectorTakenFirst() throws {
        let found = try text("6k1/6p1/5n2/3b2B1/8/8/8/3R2K1 w - - 0 1", "g1f2", before: .points(300), after: .points(0),
                             best: "g5f6 g7f6 d1d5 g8g7", reply: "g8f7 f2e2")
        #expect(found.points == ["The knight on f6 protects the bishop on d5 and is taken first.",
                                 "Then the bishop on d5 is taken."])
    }

    /// The second capture of a line follows the first.
    @Test func twoCapturesInOneLine() throws {
        let position = try Position(fen: "4k3/8/8/1p3p2/2N3N1/8/8/4K3 w - - 0 1")
        let lines = [ScoredLine(score: .centipawns(0), moves: moves("c4e3 e8e7 g4e5 e7e6")),
                     ScoredLine(score: .centipawns(-600), moves: moves("e1e2 b5c4 e2d2 f5g4"))]
        let text = try #require(Explain.good(position, moves("c4e3")[0], lines: lines)).text
        #expect(text.summary == "Saves two knights.")
        #expect(text.points == ["After Ke2, bxc4 takes the knight.", "Then fxg4 takes the knight."])
    }

    @Test func attackedMoreThanProtected() throws {
        let found = try text("4k3/8/4p3/3n4/8/1BN5/8/4K3 w - - 0 1", "e1e2", before: .points(100), after: .points(0),
                             best: "c3d5 e8f8", reply: "e8e7 e2d3")
        #expect(found.points == ["The knight on d5 isn't protected enough.", "The knight on c3 can take it."])
    }

    /// The threat on the piece that falls may have stood before the move, so the move only adds one.
    @Test func aSecondThreat() throws {
        let found = try text("7k/3q4/5r2/3N4/8/8/8/4KB2 w - - 0 1", "e1d1", before: .points(500), after: .points(0),
                             best: "f1b5 d7c8 d5f6 h8g7", reply: "h8g7 d1c1")
        #expect(found.points == ["The bishop on b5 adds another threat.", "It attacks the queen on d7.",
                                 "The rook on f6 is taken next."])
    }

    @Test func aMateAllowed() throws {
        let found = try text("r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1", "b2c4", before: .points(-300), after: .mate(-1),
                             best: "g2g3 a8e8", reply: "a8a1")
        #expect(found.summary == "Allows mate in 1.")
        #expect(found.points == ["The rook on a1 gives mate.", "The king on g1 has no way out."])
    }

    /// Points about the next best line say so, because it isn't what was played.
    @Test func whatAGoodMovePrevents() throws {
        let position = try Position(fen: "4k3/8/8/1p6/2N5/8/8/4K3 w - - 0 1")
        let lines = [ScoredLine(score: .centipawns(200), moves: moves("c4e3 e8e7")),
                     ScoredLine(score: .centipawns(-100), moves: moves("e1e2 b5c4"))]
        let text = try #require(Explain.good(position, moves("c4e3")[0], lines: lines)).text
        #expect(text.summary == "Saves a knight.")
        #expect(text.points == ["After Ke2, bxc4 takes the knight."])
    }

    @Test func aMateAvoided() throws {
        let position = try Position(fen: "r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1")
        let lines = [ScoredLine(score: .centipawns(-200), moves: moves("g2g3 a8e8")),
                     ScoredLine(score: .mate(-1), moves: moves("b2c4 a8a1"))]
        let text = try #require(Explain.good(position, moves("g2g3")[0], lines: lines)).text
        #expect(text.points == ["After Nc4, the rook on a1 gives mate.", "The king on g1 has no way out."])
    }
}
