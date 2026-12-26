import ChessCore
import Testing

@testable import Review

/// An engine score as seen by the player who moves: hundredths of a pawn, or moves to a mate, negative for being
/// mated.
enum Own: Sendable {
    case points(Int), mate(Int)

    func score(_ side: Side) -> Score {
        let sign = side == .white ? 1 : -1
        return switch self {
        case .points(let value): .centipawns(sign * value)
        case .mate(let moves): .mate(sign * moves)
        }
    }
}

/// Every mark must say truly which piece stands on its square at that point of the line, and there are three at most.
func check(marks reason: Reason) {
    #expect(reason.marks.count <= 3)
    for mark in reason.marks {
        let position = reason.line.moves.prefix(mark.ply).reduce(reason.position) { $0.applying($1) }
        #expect(position.piece(on: mark.square) == mark.piece, "\(mark.square.name) after \(mark.ply)")
    }
}

/// Data reference, section 15, steps 1 and 2 for slips. Each case also runs with the colours swapped.
@Suite struct SlipReasonTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let fen, move: String
        let before, after: Own
        /// The best line from the position, and the line that follows the move played.
        let best, reply: String
        let claim: Reason.Claim?
        var pattern: Reason.Pattern?
        var squares: [String] = []
    }

    private static func lost(_ taken: PieceKind..., for given: [PieceKind] = []) -> Reason.Material {
        Reason.Material(taken: taken, given: given)
    }

    static let cases: [Case] = [
        Case(testDescription: "a knight is left where a pawn takes it",
             fen: "4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1", move: "c3d5", before: .points(100), after: .points(-200),
             best: "e1e2 e8e7", reply: "e6d5 e1e2", claim: .loses(lost(.knight)),
             pattern: .leftUnprotected, squares: ["d5", "e6"]),
        Case(testDescription: "a rook that could be taken is left",
             fen: "4k3/8/8/3r4/2B5/8/8/4K3 w - - 0 1", move: "e1e2", before: .points(400), after: .points(-200),
             best: "c4d5 e8e7", reply: "d5h5 e2d3", claim: .misses(lost(.rook)),
             pattern: .leftUnprotected, squares: ["d5", "c4"]),
        Case(testDescription: "missing one pawn counts",
             fen: "4k3/8/8/3p4/8/8/8/3RK3 w - - 0 1", move: "e1e2", before: .points(100), after: .points(0),
             best: "d1d5 e8e7", reply: "e8e7 e2d3", claim: .misses(lost(.pawn)),
             pattern: .leftUnprotected, squares: ["d5", "d1"]),
        Case(testDescription: "a rook for a bishop is the exchange",
             fen: "4k3/8/4p3/3b4/8/8/8/3RK3 w - - 0 1", move: "d1d5", before: .points(100), after: .points(-100),
             best: "e1e2 e8e7", reply: "e6d5 e1e2", claim: .loses(lost(.rook, for: [.bishop])),
             pattern: .leftUnprotected, squares: ["d5", "e6"]),
        Case(testDescription: "both lines end level",
             fen: "4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1", move: "c3e4", before: .points(100), after: .points(0),
             best: "e1e2 e8e7", reply: "e8e7 e1e2", claim: nil),
        Case(testDescription: "the best line's last capture is not answered yet",
             fen: "4k3/8/4p3/3n4/8/2N5/8/4K3 w - - 0 1", move: "e1d2", before: .points(100), after: .points(0),
             best: "e1e2 e8f8 c3d5", reply: "e8f8 d2d3", claim: nil),
        Case(testDescription: "a line that never comes to rest proves nothing",
             fen: "r3k3/6b1/8/8/8/8/6B1/R3K3 w - - 0 1", move: "e1e2", before: .points(500), after: .points(0),
             best: "g2a8 e8e7", reply: "e8e7 e2e1 e7e8", claim: nil),

        // Mate
        Case(testDescription: "the move allows mate in one",
             fen: "r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1", move: "b2c4", before: .points(-300), after: .mate(-1),
             best: "g2g3 a8e8", reply: "a8a1", claim: .allowsMate(1), squares: ["a1", "g1"]),
        Case(testDescription: "a mate in one is missed",
             fen: "6k1/5ppp/8/8/8/8/5PPP/1R4K1 w - - 0 1", move: "g2g3", before: .mate(1), after: .points(300),
             best: "b1b8", reply: "g8f8 g1g2", claim: .missesMate(1), squares: ["b8", "g8"]),
        Case(testDescription: "a mate in two is missed",
             fen: "7k/8/8/8/8/8/R7/1R4K1 w - - 0 1", move: "g1g2", before: .mate(2), after: .points(900),
             best: "a2a7 h8g8 b1b8", reply: "h8g8 g2g3", claim: .missesMate(2), squares: ["b8", "g8"]),
        Case(testDescription: "a line that stops short of the mate shows none",
             fen: "r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1", move: "b2c4", before: .points(-300), after: .mate(-1),
             best: "g2g3 a8e8", reply: "a8a2 g1f1", claim: nil),
        Case(testDescription: "a mate of another length than the score's is not shown",
             fen: "r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1", move: "b2c4", before: .points(-300), after: .mate(-3),
             best: "g2g3 a8e8", reply: "a8a1", claim: nil),
        Case(testDescription: "a mate too long to show leaves the material that is lost",
             fen: "4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 1", move: "c3d5", before: .points(100), after: .mate(-9),
             best: "e1e2 e8e7", reply: "e6d5 e1e2", claim: .loses(lost(.knight)),
             pattern: .leftUnprotected, squares: ["d5", "e6"]),
        Case(testDescription: "a move that gets mated is not blamed for material it could have won",
             fen: "4k3/8/8/3r4/2B5/8/8/4K3 w - - 0 1", move: "e1e2", before: .points(400), after: .mate(-9),
             best: "c4d5 e8e7", reply: "d5h5 e2d3", claim: nil),
        Case(testDescription: "a missed mate too long to show leaves the material",
             fen: "4k3/8/8/3r4/2B5/8/8/4K3 w - - 0 1", move: "e1e2", before: .mate(9), after: .points(-200),
             best: "c4d5 e8e7", reply: "d5h5 e2d3", claim: .misses(lost(.rook)),
             pattern: .leftUnprotected, squares: ["d5", "c4"]),

        // Material without a pattern
        Case(testDescription: "lost on the third move, which has no name",
             fen: "4k3/8/8/3n4/8/8/7P/4K3 w - - 0 1", move: "e1d2", before: .points(0), after: .points(-300),
             best: "e1e2 e8e7", reply: "d5f6 d2c3 f6g4 c3b3 g4h2 b3a3", claim: .loses(lost(.pawn)),
             squares: ["h2"]),
        // The rooks are traded, and only the pawn is what the line wins.
        Case(testDescription: "only the pieces named are numbered", fen: "3rk3/8/8/1r6/8/8/1P6/3RK3 w - - 0 1",
             move: "e1e2", before: .points(0), after: .points(-150), best: "e1f2 e8e7",
             reply: "d8d1 e2d1 b5b2 d1e1", claim: .loses(lost(.pawn)), squares: ["b2"]),
    ]

    private func reason(_ test: Case, mirror: Bool) throws -> Reason? {
        let position = try Position(fen: mirror ? mirrored(fen: test.fen) : test.fen)
        func line(_ text: String) -> [Move] { moves(mirror ? mirrored(line: text) : text) }
        let side = position.sideToMove
        return Explain.slip(position, line(test.move)[0], before: test.before.score(side),
                            after: test.after.score(side), best: line(test.best), reply: line(test.reply))
    }

    @Test(arguments: cases, [false, true]) func explains(_ test: Case, mirror: Bool) throws {
        let found = try reason(test, mirror: mirror)
        #expect(found?.claim == test.claim)
        #expect(found?.pattern == test.pattern)
        let squares = mirror ? test.squares.map(mirrored(square:)) : test.squares
        #expect(found?.marks.map(\.square.name) ?? [] == squares)
        if let found { check(marks: found) }
    }
}

/// Section 15's rules for good moves: the move's line against the best of the others, from the second pass.
@Suite struct GoodReasonTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let fen, move: String
        /// Best first.
        let lines: [(Own, String)]
        let claim: Reason.Claim?
        var pattern: Reason.Pattern?
        var squares: [String] = []
    }

    static let cases: [Case] = [
        Case(testDescription: "the fork wins a rook", fen: "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", move: "b5c7",
             lines: [(.points(500), "b5c7 e8d7 c7a8 d7c6"), (.points(0), "e1e2 e8e7")],
             claim: .wins(.init(taken: [.rook])), pattern: .fork, squares: ["c7", "e8", "a8"]),
        Case(testDescription: "moving the knight saves it", fen: "4k3/8/8/1p6/2N5/8/8/4K3 w - - 0 1", move: "c4e3",
             lines: [(.points(200), "c4e3 e8e7"), (.points(-100), "e1e2 b5c4")],
             claim: .saves(.init(taken: [.knight])), squares: ["c4"]),
        // The bishop isn't saved, it is traded, so no piece can be named as saved.
        Case(testDescription: "trading the bishop saves material", fen: "4k3/3n4/p7/1B6/8/8/8/4K3 w - - 0 1",
             move: "b5d7", lines: [(.points(0), "b5d7 e8d7"), (.points(-300), "e1e2 a6b5")],
             claim: .saves(.init()), squares: ["b5"]),
        // The knight passes the pawn on the board, which changes nothing about what is kept.
        Case(testDescription: "retreating the knight saves it", fen: "4k3/8/8/1p6/2N5/3P4/8/4K3 w - - 0 1",
             move: "c4b2", lines: [(.points(100), "c4b2 e8e7"), (.points(-200), "e1e2 b5c4 e2e3")],
             claim: .saves(.init(taken: [.knight])), squares: ["c4"]),
        Case(testDescription: "the move mates", fen: "6k1/5ppp/8/8/8/8/5PPP/1R4K1 w - - 0 1", move: "b1b8",
             lines: [(.mate(1), "b1b8"), (.points(300), "g2g3 g8f8")],
             claim: .forcesMate(1), squares: ["b8", "g8"]),
        Case(testDescription: "the next best move gets mated", fen: "r5k1/5ppp/8/8/8/8/1N3PPP/6K1 w - - 0 1",
             move: "g2g3", lines: [(.points(-200), "g2g3 a8e8"), (.mate(-1), "b2c4 a8a1")],
             claim: .avoidsMate(1), squares: ["a1", "g1"]),
        Case(testDescription: "another move wins the same rook", fen: "r3k3/8/8/1N6/8/5B2/8/4K3 w - - 0 1", move: "b5c7",
             lines: [(.points(500), "b5c7 e8d7 c7a8 d7c6"), (.points(450), "f3a8 e8d7")],
             claim: nil),
        Case(testDescription: "the other line never comes to rest", fen: "r3k3/6b1/8/8/8/8/6B1/R3K3 w - - 0 1",
             move: "g2a8", lines: [(.points(500), "g2a8 e8e7"), (.points(0), "e1e2 e8e7 e2e1 e7e8")], claim: nil),
        // What a mate too long to show wins on the way is not why the move is good.
        Case(testDescription: "a longer mate is not told as material", fen: "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1",
             move: "b5c7", lines: [(.mate(9), "b5c7 e8d7 c7a8 d7c6"), (.points(0), "e1e2 e8e7")], claim: nil),
        Case(testDescription: "nor is it when the next best move gets mated slowly",
             fen: "4k3/8/8/1p6/2N5/8/8/4K3 w - - 0 1", move: "c4e3",
             lines: [(.points(200), "c4e3 e8e7"), (.mate(-9), "e1e2 b5c4")], claim: nil),
        Case(testDescription: "the move is not among the lines", fen: "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1",
             move: "b5d4", lines: [(.points(500), "b5c7 e8d7 c7a8 d7c6"), (.points(0), "e1e2 e8e7")], claim: nil),
    ]

    @Test(arguments: cases, [false, true]) func explains(_ test: Case, mirror: Bool) throws {
        let position = try Position(fen: mirror ? mirrored(fen: test.fen) : test.fen)
        func line(_ text: String) -> [Move] { moves(mirror ? mirrored(line: text) : text) }
        let lines = test.lines.map { ScoredLine(score: $0.0.score(position.sideToMove), moves: line($0.1)) }
        let found = Explain.good(position, line(test.move)[0], lines: lines)
        #expect(found?.claim == test.claim)
        #expect(found?.pattern == test.pattern)
        let squares = mirror ? test.squares.map(mirrored(square:)) : test.squares
        #expect(found?.marks.map(\.square.name) ?? [] == squares)
        if let found { check(marks: found) }
    }
}

@Suite struct GameReasonTests {
    /// A review gives reasons to its slips and its confirmed good moves, by half-move from 1, and to nothing else.
    @Test func followsTheLabels() throws {
        var figures = try input("e2e4 e7e5 d1h5 b8c6 h5f7 e8f7", chances: [52, 52, 52, 40, 40, 5, 5])
        figures.lines[4] = moves("f1c4 g7g6")
        figures.lines[5] = moves("e8f7 g1f3")
        let review = try GameReview(figures)
        let reasons = review.reasons(for: figures)
        #expect(review.moves.map(\.label)[4] == .blunder)
        #expect(reasons.keys.sorted() == [5])
        #expect(reasons[5]?.claim == .loses(.init(taken: [.queen], given: [.pawn])))
    }
}
