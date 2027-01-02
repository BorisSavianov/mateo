import ChessCore
import Foundation
import Testing

@testable import Review

/// The 120 games of Phase 5 and the good moves of Phase 8, from the same stored lines as the test programs.
/// Their verdicts are in ReasonReference.swift.
///
/// Run with REASONS_OUT set to a path to write every reason there, for Scripts/check-reasons.py.
@Suite struct RealReasonTests {
    struct Analysed: Decodable {
        struct Line: Decodable {
            let k: String
            let v: Int
            let pv: [String]
        }

        let u: [String]
        let f: [String]
        /// The first two lines of each position, from the side to move. Nil where the game is over.
        let a: [[String: Line]?]
        let p: [[String: Double]]
    }

    struct Candidate: Decodable {
        let k, f, u: String
        /// Each line as its kind of score, the score from the side to move, and the moves.
        let lines: [ScoredLine]

        private enum Keys: String, CodingKey { case k, f, u, l }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Keys.self)
            k = try values.decode(String.self, forKey: .k)
            f = try values.decode(String.self, forKey: .f)
            u = try values.decode(String.self, forKey: .u)
            let side = try Position(fen: f).sideToMove
            var list = try values.nestedUnkeyedContainer(forKey: .l)
            var lines: [ScoredLine] = []
            while !list.isAtEnd {
                var entry = try list.nestedUnkeyedContainer()
                let kind = try entry.decode(String.self), value = try entry.decode(Int.self)
                let pv = try entry.decode([String].self)
                lines.append(ScoredLine(score: score(kind, value, side), moves: pv.map { Move(uci: $0)! }))
            }
            self.lines = lines
        }
    }

    static let experiments = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "docs/experiments")

    static func load<Value: Decodable>(_ type: Value.Type, _ path: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(contentsOf: experiments.appending(path: path)))
    }

    /// The engine counts from the side to move, a review from White's.
    static func score(_ kind: String, _ value: Int, _ side: Side) -> Score {
        let white = side == .white ? value : -value
        return kind == "mate" ? .mate(white) : .centipawns(white)
    }

    /// One stored game as a review's figures.
    static func input(_ game: Analysed) throws -> ReviewInput {
        let positions = try game.f.map { try Position(fen: $0) }
        let scores = zip(positions, game.a).map { position, lines -> PositionScore? in
            guard let best = lines?["1"] else { return nil }
            let second = lines?["2"].map { score($0.k, $0.v, position.sideToMove) }
            return PositionScore(best: score(best.k, best.v, position.sideToMove), second: second)
        }
        let found = zip(game.u, game.p).map { Int((($1[$0] ?? 0) * 1000).rounded()) }
        return ReviewInput(start: positions[0], moves: game.u.map { Move(uci: $0)! }, scores: scores,
                           lines: game.a.map { $0?["1"]?.pv.map { Move(uci: $0)! } ?? [] }, found: found)
    }

    struct Slip {
        let game, index: Int
        let label, verdict: String
        /// The test program showed something, and named a mate or a pattern.
        var shown: Bool { verdict != "-" }
        var named: Bool {
            verdict.hasSuffix("mate in")
                || (verdict.contains(": ") && !verdict.hasSuffix("longer line") && !verdict.hasSuffix("exchanges"))
        }
    }

    static let slips = referenceSlips.split(separator: "\n").map { line in
        let parts = line.split(separator: " ", maxSplits: 3)
        return Slip(game: Int(parts[0])!, index: Int(parts[1])!, label: String(parts[2]), verdict: String(parts[3]))
    }

    static func reason(_ slip: Slip, _ input: ReviewInput) -> Reason? {
        let position = input.moves[..<slip.index].reduce(input.start) { $0.applying($1) }
        return Explain.slip(position, input.moves[slip.index], before: input.scores[slip.index]!.best,
                            after: input.scores[slip.index + 1]?.best, best: input.lines[slip.index],
                            reply: input.lines[slip.index + 1])
    }

    static func isNamed(_ reason: Reason?) -> Bool {
        switch reason?.claim {
        case .allowsMate, .missesMate, .forcesMate, .avoidsMate: true
        default: reason?.pattern != nil
        }
    }

    /// Why the app and the test program can differ about whether a slip has a reason at all.
    static func cause(_ slip: Slip, _ input: ReviewInput, _ reason: Reason?) -> String {
        let position = input.moves[..<slip.index].reduce(input.start) { $0.applying($1) }
        let before = input.scores[slip.index]!.best, after = input.scores[slip.index + 1]?.best
        let side = position.sideToMove
        let mate = after?.mate(by: side.opposite) ?? before.mate(by: side)
        let played = Count(position, [input.moves[slip.index]] + input.lines[slip.index + 1])
        let better = Count(position, input.lines[slip.index])
        if let mate, mate > Explain.longestMate, reason == nil {
            if played == nil || better == nil { return "mate too long to show, and a line never comes to rest" }
            if after?.mate(by: side.opposite) != nil, better!.balance > played!.balance, played!.balance >= 0 {
                return "mate too long to show, and nothing is lost on the way"
            }
            return "mate too long to show, and no material between the lines"
        }
        if reason == nil, played == nil || better == nil { return "a line never comes to rest" }
        if let played, let better, (reason != nil) != (better.balance - played.balance >= 1) {
            return "unexplained: counts differ"
        }
        return "the counts at the quiet points differ"
    }

    @Test func explainsTheSameSlips() throws {
        let games = try Self.load([Analysed].self, "phase5/results/lines.json")
        let inputs = try games.map(Self.input)
        var totals: [String: (slips: Int, theirs: Int, ours: Int, theirNamed: Int, ourNamed: Int)] = [:]
        var causes: [String: Int] = [:]
        var names: [String: Int] = [:]
        var report = ""
        for slip in Self.slips {
            let input = inputs[slip.game]
            let reason = Self.reason(slip, input)
            var total = totals[slip.label] ?? (0, 0, 0, 0, 0)
            total.slips += 1
            total.theirs += slip.shown ? 1 : 0
            total.ours += reason != nil ? 1 : 0
            total.theirNamed += slip.named ? 1 : 0
            total.ourNamed += Self.isNamed(reason) ? 1 : 0
            totals[slip.label] = total
            if let reason { check(marks: reason) }

            let where_ = "game \(slip.game) half-move \(slip.index + 1) (\(slip.label))"
            if slip.shown != (reason != nil) {
                let cause = Self.cause(slip, input, reason)
                causes["\(slip.shown ? "only the test program" : "only the app"): \(cause)", default: 0] += 1
                report += "\(where_): test \(slip.verdict) | app \(Self.describe(reason)) | \(cause)\n"
            } else if let reason, slip.named != Self.isNamed(reason)
                        || (slip.named && !slip.verdict.hasSuffix("mate in")
                            && !slip.verdict.hasSuffix(Self.theirName(reason.pattern))) {
                let change = "test \(slip.verdict) | app \(Self.describe(reason))"
                names["\(slip.verdict) -> \(Self.describe(reason))", default: 0] += 1
                report += "\(where_): \(change) | name\n"
            }
        }
        // What the test program showed and the app doesn't, and why. The app explains no slip the program didn't.
        #expect(causes == [
            "only the test program: a line never comes to rest": 24,
            "only the test program: mate too long to show, and a line never comes to rest": 1,
            "only the test program: mate too long to show, and no material between the lines": 1,
            "only the test program: mate too long to show, and nothing is lost on the way": 1,
        ])
        let expected = ["blunder": [454, 338, 323, 197, 177], "mistake": [510, 237, 231, 82, 73],
                        "inaccuracy": [696, 276, 270, 81, 73]]
        for label in ["blunder", "mistake", "inaccuracy"] {
            let t = totals[label]!
            #expect([t.slips, t.theirs, t.ours, t.theirNamed, t.ourNamed] == expected[label]!)
            print("\(label): \(t.slips) slips; explained \(t.ours) (test \(t.theirs)); mate or pattern "
                    + "\(t.ourNamed) (test \(t.theirNamed))")
        }
        for (cause, count) in causes.sorted(by: { $0.key < $1.key }) { print(count, cause) }
        for (name, count) in names.sorted(by: { $0.key < $1.key }) { print(count, name) }
        if let path = ProcessInfo.processInfo.environment["REASONS_DIFF"] {
            try report.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    /// The test program's words for a pattern.
    static func theirName(_ pattern: Reason.Pattern?) -> String {
        switch pattern {
        case .promotion: "promotion"
        case .leftUnprotected: "left unprotected"
        case .cheaperPiece: "taken by a cheaper piece"
        case .attackedMore: "attacked more often than protected"
        case .pinnedProtector: "its protector is pinned"
        case .doubleCheck: "double check"
        case .fork: "fork"
        case .discoveredCheck: "discovered check"
        case .discoveredAttack: "discovered attack"
        case .skewer: "skewer"
        case .protectorRemoved: "protector removed"
        case .pin: "pin"
        case .trappedPiece: "trapped piece"
        case .checkWinsTime: "check wins time"
        case .twoThreats: "two threats at once"
        case nil: "longer line"
        }
    }

    static func describe(_ reason: Reason?) -> String {
        guard let reason else { return "-" }
        return switch reason.claim {
        case .allowsMate: "allows mate"
        case .missesMate: "misses mate"
        case .forcesMate: "forces mate"
        case .avoidsMate: "avoids mate"
        case .loses: "loses: \(theirName(reason.pattern))"
        case .misses: "misses: \(theirName(reason.pattern))"
        case .wins: "wins: \(theirName(reason.pattern))"
        case .saves: "saves"
        }
    }

    @Test func explainsTheSameGoodMoves() throws {
        let candidates = try Self.load([Candidate].self, "phase8/good.json")
        var counts: [String: (confirmed: Int, theirs: Int, ours: Int, theirNamed: Int, ourNamed: Int)] = [:]
        for line in referenceGoodMoves.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2)
            let candidate = candidates[Int(parts[0])!]
            let verdict = parts[2].split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard verdict[0] != "label not confirmed" else { continue }
            let position = try Position(fen: candidate.f)
            let reason = Explain.good(position, Move(uci: candidate.u)!, lines: candidate.lines)
            var count = counts[candidate.k] ?? (0, 0, 0, 0, 0)
            let theirs = !["nothing proven", "mate too long", "mate against too long"].contains(verdict[0])
            let theirNamed = !["", "longer line", "exchanges"].contains(verdict[1])
            count.confirmed += 1
            count.theirs += theirs ? 1 : 0
            count.ours += reason != nil ? 1 : 0
            count.theirNamed += theirNamed ? 1 : 0
            count.ourNamed += reason?.pattern != nil ? 1 : 0
            counts[candidate.k] = count
            if let reason { check(marks: reason) }
            if theirs != (reason != nil) || theirNamed != (reason?.pattern != nil)
                || (theirNamed && verdict[1] != Self.theirName(reason?.pattern)) {
                print("good \(parts[0]) (\(candidate.k)): test \(verdict[0]) \(verdict[1]) | app "
                        + "\(Self.describe(reason))  \(candidate.f) \(candidate.u)")
            }
        }
        #expect(counts.mapValues { [$0.confirmed, $0.theirs, $0.ours] }
                    == ["Brilliant": [67, 40, 40], "Strong": [41, 27, 27]])
        for (kind, c) in counts.sorted(by: { $0.key < $1.key }) {
            print("\(kind): \(c.confirmed) confirmed; explained \(c.ours) (test \(c.theirs)); "
                    + "with a pattern \(c.ourNamed) (test \(c.theirNamed))")
        }
    }

    /// The whole review of a game, its reasons included, with the first pass's lines standing in for the second.
    @Test func takesWellUnderATenthOfASecond() throws {
        let games = try Self.load([Analysed].self, "phase5/results/lines.json")
        var slowest = Duration.zero
        var total = Duration.zero
        for game in games {
            var input = try Self.input(game)
            let positions = try game.f.map { try Position(fen: $0) }
            for index in input.moves.indices {
                input.secondPass[index + 1] = ["1", "2"].compactMap { rank in
                    game.a[index]?[rank].map { line in
                        ScoredLine(score: Self.score(line.k, line.v, positions[index].sideToMove),
                                   moves: line.pv.map { Move(uci: $0)! })
                    }
                }
            }
            let time = try ContinuousClock().measure {
                let review = try GameReview(input)
                for reason in review.reasons(for: input).values { _ = reason.text }
            }
            slowest = max(slowest, time)
            total += time
        }
        print("review with reasons: \(total / games.count) a game on average, \(slowest) at most")
        #expect(isSharedMachine || slowest < .milliseconds(100))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["REASONS_OUT"] != nil))
    func writesEveryReasonForTheChecker() throws {
        let inputs = try Self.load([Analysed].self, "phase5/results/lines.json").map(Self.input)
        var records: [[String: Any]] = []
        for slip in Self.slips {
            if let reason = Self.reason(slip, inputs[slip.game]) {
                records.append(Self.record(reason, ["kind": "slip", "game": slip.game, "index": slip.index]))
            }
        }
        let candidates = try Self.load([Candidate].self, "phase8/good.json")
        for line in referenceGoodMoves.split(separator: "\n") where !line.contains("label not confirmed") {
            let index = Int(line.split(separator: " ")[0])!
            let candidate = candidates[index]
            let position = try Position(fen: candidate.f)
            if let reason = Explain.good(position, Move(uci: candidate.u)!, lines: candidate.lines) {
                records.append(Self.record(reason, ["kind": "good", "index": index]))
            }
        }
        let data = try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: URL(filePath: ProcessInfo.processInfo.environment["REASONS_OUT"]!))
    }

    static func record(_ reason: Reason, _ source: [String: Any]) -> [String: Any] {
        func line(_ line: Reason.Line) -> [String: Any] {
            ["moves": line.moves.map(\.uci), "counted": line.counted, "balance": line.balance]
        }
        var claim: [String: Any] = [:]
        switch reason.claim {
        case .allowsMate(let moves): claim = ["type": "allowsMate", "moves": moves]
        case .missesMate(let moves): claim = ["type": "missesMate", "moves": moves]
        case .forcesMate(let moves): claim = ["type": "forcesMate", "moves": moves]
        case .avoidsMate(let moves): claim = ["type": "avoidsMate", "moves": moves]
        case .loses(let material), .misses(let material), .wins(let material), .saves(let material):
            claim = ["type": describeType(reason.claim), "taken": material.taken.map { String($0.letter) },
                     "given": material.given.map { String($0.letter) }]
        }
        var record = source
        record["claim"] = claim
        record["pattern"] = reason.pattern.map { "\($0)" } ?? NSNull()
        record["fen"] = reason.position.fen
        record["line"] = line(reason.line)
        record["other"] = reason.other.map(line) ?? NSNull()
        record["marks"] = reason.marks.map { mark in
            ["role": "\(mark.role)", "square": mark.square.name, "ply": mark.ply,
             "piece": mark.piece.side == .white ? String(mark.piece.kind.letter).uppercased()
                : String(mark.piece.kind.letter)] as [String: Any]
        }
        record["summary"] = reason.text.summary
        record["points"] = reason.text.points
        return record
    }

    static func describeType(_ claim: Reason.Claim) -> String {
        switch claim {
        case .loses: "loses"
        case .misses: "misses"
        case .wins: "wins"
        case .saves: "saves"
        default: ""
        }
    }
}
