import ChessCore
import Foundation
import Testing

/// The reader against python-chess. The committed files are its own (Fixtures/pgn-reference.py).
/// To compare a file of your own, write its reference with the same script and run
/// `PGN_SAMPLE=games.pgn PGN_REFERENCE=games.jsonl swift test -c release --filter PGNReference`.
@Suite struct PGNReferenceTests {
    struct Game: Decodable {
        let errors: Int
        let white, black: String?
        let result: String
        let id, begun: String?
        let comment: String
        let end: String?
        let line: [Node]
    }

    struct Node: Decodable {
        let m: String
        let n: [Int]
        let c, s: String
        let k: Int?
        let e: [String: Int]?
        let v: [[Node]]
    }

    static func words(_ text: String?) -> String {
        (text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Where the two lines first differ, or nil.
    static func difference(_ ours: [PGNMove], _ theirs: [Node]) -> String? {
        for (i, (move, node)) in zip(ours, theirs).enumerated() {
            let score: [String: Int]? = switch move.eval {
            case .centipawns(let value): ["cp": value]
            case .mate(let moves): ["mate": moves]
            case nil: nil
            }
            if move.move.uci != node.m { return "move \(i): \(move.move.uci), not \(node.m)" }
            if Set(move.nags).sorted() != node.n { return "marks of \(node.m): \(move.nags), not \(node.n)" }
            if words(move.comment) != node.c { return "comment of \(node.m): \(words(move.comment)), not \(node.c)" }
            if words(move.commentBefore) != node.s { return "comment before \(node.m)" }
            if move.clock != node.k { return "clock of \(node.m): \(move.clock ?? -1), not \(node.k ?? -1)" }
            if score != node.e { return "score of \(node.m)" }
            if move.variations.count != node.v.count { return "variations of \(node.m): \(move.variations.count), not \(node.v.count)" }
            for (inner, expected) in zip(move.variations, node.v) {
                if let found = difference(inner, expected) { return "in a variation at \(node.m), " + found }
            }
        }
        return ours.count == theirs.count ? nil : "\(ours.count) moves, not \(theirs.count)"
    }

    static func difference(_ ours: PGNGame, _ theirs: Game) -> String? {
        if let found = difference(ours.moves, theirs.line) { return found }
        if ours.white != theirs.white || ours.black != theirs.black { return "players" }
        if words(ours.comment) != theirs.comment { return "comment of the game" }
        if let id = theirs.id, ours.recordID != id { return "record ID" }
        if let begun = theirs.begun, ours.begun != begun { return "begun \(ours.begun ?? "nil"), not \(begun)" }
        let result = ["1-0": GameResult.white, "0-1": .black, "1/2-1/2": .draw][theirs.result]
        let ends: [String: EndReason] = ["checkmate": .checkmate, "stalemate": .stalemate, "material": .material,
                                         "repetition": .repetition, "fifty": .fifty]
        let onBoard = theirs.end.flatMap { ends[$0] }
        // The file's result counts. Without one, only the board can end the game.
        if let result, ours.outcome?.result != result { return "result \(theirs.result)" }
        if result == nil, (ours.outcome == nil) != (onBoard == nil) { return "end without a result" }
        // A rule is named only if the board bears it out.
        if let reason = ours.outcome?.reason, ends.values.contains(reason), reason != onBoard {
            return "claims \(reason), the board says \(theirs.end ?? "nothing")"
        }
        let drawn = onBoard != .checkmate
        if let onBoard, result == nil || (result == .draw) == drawn, ours.outcome?.reason != onBoard {
            return "misses \(onBoard)"
        }
        return nil
    }

    /// Reads both files side by side. Games python-chess had trouble with are counted apart.
    static func compare(_ pgn: Data, _ reference: Data) throws -> (same: Int, different: [String], troubled: Int, leftOut: [PGNProblem]) {
        let lines = reference.split(separator: UInt8(ascii: "\n"))
        var reader = try PGNReader(pgn)
        var same = 0, troubled = 0, number = 0
        var different: [String] = []
        var leftOut: [PGNProblem] = []
        while let entry = reader.next() {
            try #require(number < lines.count, "more games than python-chess reads")
            let theirs = try JSONDecoder().decode(Game.self, from: lines[number])
            number += 1
            switch entry {
            case .skipped(let problem):
                if theirs.errors == 0, !theirs.line.isEmpty { different.append("game \(number) left out: \(problem.kind)") }
                leftOut.append(problem)
            case .game(let game):
                if theirs.errors > 0 {
                    troubled += 1
                } else if let found = difference(game, theirs) {
                    different.append("game \(number): \(found)")
                } else {
                    same += 1
                }
            }
        }
        #expect(number == lines.count, "python-chess reads \(lines.count) games")
        return (same, different, troubled, leftOut)
    }

    @Test func agreesWithPythonChessOnItsOwnFile() throws {
        func fixture(_ type: String) throws -> Data {
            try Data(contentsOf: Bundle.module.url(forResource: "python-chess", withExtension: type, subdirectory: "Fixtures")!)
        }
        let found = try Self.compare(try fixture("pgn"), try fixture("jsonl"))
        #expect(found.different.isEmpty, "\(found.different.prefix(5))")
        #expect(found.same == 150 && found.troubled == 0 && found.leftOut.isEmpty)
    }

    static let sample = ProcessInfo.processInfo.environment["PGN_SAMPLE"]

    @Test(.enabled(if: sample != nil)) func agreesWithPythonChessOnASample() throws {
        let environment = ProcessInfo.processInfo.environment
        let found = try Self.compare(Data(contentsOf: URL(filePath: try #require(Self.sample))),
                                     Data(contentsOf: URL(filePath: try #require(environment["PGN_REFERENCE"]))))
        print("SAMPLE \(Self.sample!): \(found.same) the same, \(found.different.count) different,",
              "\(found.troubled) python-chess had trouble with, \(found.leftOut.count) left out")
        for line in found.different.prefix(20) { print("SAMPLE   \(line)") }
        for problem in found.leftOut.prefix(10) { print("SAMPLE   left out: \(problem)") }
        #expect(found.different.isEmpty)
    }
}
