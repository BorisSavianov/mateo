import ChessCore
import Engines
import Foundation
import Testing

@testable import Review

/// The test the reading had to pass before it got a screen (docs/experiments/learn/gate.md): what it says about
/// the slips of real games, with the engine the app has. Run with READING_OUT set to a path, then give the file to
/// Scripts/check-reading.py. With READING_IN as well, it reads the positions of that file again from the lines
/// stored there, without the engine.
@Suite struct ReadingGate {
    static let output = ProcessInfo.processInfo.environment["READING_OUT"]
    static let stored = ProcessInfo.processInfo.environment["READING_IN"]
    static let network = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Vendor/downloads/\(Stockfish.networkName)")

    struct Entry: Codable {
        struct Line: Codable {
            let score: String
            let moves: [String]
        }

        struct Claim: Codable {
            let kind, side, square, sentence: String
        }

        struct Deed: Codable {
            let name, detail, sentence: String
        }

        let game, ply: Int
        let fen, played, summary: String
        let lines: [Line]
        let facts: [Claim]
        let moves, playedKind: String?
        let deeds: [Deed]
    }

    struct Slip: Sendable {
        let game, ply: Int
        let position: Position
        let played: Move
    }

    @Test(.enabled(if: output != nil && stored != nil)) func readTheStoredLinesAgain() throws {
        let old = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: URL(filePath: Self.stored!)))
        let entries = try old.compactMap { entry -> Entry? in
            let slip = Slip(game: entry.game, ply: entry.ply, position: try Position(fen: entry.fen), played: Move(uci: entry.played)!)
            let lines = entry.lines.map { line in
                ScoredLine(score: RealGameTests.score(Substring(line.score)), moves: line.moves.map { Move(uci: $0)! })
            }
            let reading = Reading(slip.position, lines: lines, played: slip.played)
            return reading.state == .read ? Self.entry(slip, reading, lines) : nil
        }
        try Self.write(entries)
    }

    @Test(.enabled(if: output != nil && stored == nil)) func readTheSlipsOfRealGames() async throws {
        var slips: [Slip] = []
        for (number, game) in RealGameTests.games.enumerated() {
            let input = RealGameTests.input(game), review = try GameReview(input)
            var position = input.start
            for (ply, move) in input.moves.enumerated() {
                if review.moves[ply].loss >= Reading.allowance {
                    slips.append(Slip(game: number, ply: ply, position: position, played: move))
                }
                position = position.applying(move)
            }
        }
        // Spread over all the games, not the first ones only.
        let step = max(1, slips.count / 640), chosen = stride(from: 0, to: slips.count, by: step).map { slips[$0] }
        let width = max(1, ProcessInfo.processInfo.activeProcessorCount - 2)
        let engine = try Stockfish(network: Self.network, searches: width)
        let readings = try await withThrowingTaskGroup(of: (Int, Reading, [ScoredLine]).self) { group in
            var found: [Int: (Reading, [ScoredLine])] = [:], next = 0
            func add() {
                guard next < chosen.count else { return }
                let index = next, slip = chosen[next]
                next += 1
                group.addTask {
                    let result = try await engine.search(slip.position, nodes: 3_000_000, lines: 3, priority: .background)
                    let lines = result.lines.map { Self.scored($0, slip.position.sideToMove) }
                    return (index, Reading(slip.position, lines: lines, played: slip.played), lines)
                }
            }
            for _ in 0..<width { add() }
            while let (index, reading, lines) = try await group.next() {
                found[index] = (reading, lines)
                add()
            }
            return found
        }
        var entries: [Entry] = []
        for (index, slip) in chosen.enumerated() {
            let (reading, lines) = readings[index]!
            guard reading.state == .read, entries.count < 400 else { continue }
            entries.append(Self.entry(slip, reading, lines))
        }
        print("G|slips \(slips.count), searched \(chosen.count), quiet among them \(readings.values.filter { $0.0.state == .read }.count)")
        try Self.write(entries)
    }

    private static func write(_ entries: [Entry]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(entries).write(to: URL(filePath: output!))
        func share(_ list: [Entry]) -> Int { list.isEmpty ? 0 : list.filter { !$0.deeds.isEmpty }.count * 100 / list.count }
        let late = entries.filter { $0.ply >= 20 }
        print("G|kept \(entries.count), with a deed \(share(entries))%, after move ten \(late.count) with a deed \(share(late))%")
    }

    private static func scored(_ line: SearchResult.Line, _ side: Side) -> ScoredLine {
        let score: Score = switch line.score {
        case .centipawns(let value): Score(centipawns: value, for: side)
        case .mate(let plies): Score(mateInHalfMoves: plies, for: side)
        }
        return ScoredLine(score: score, moves: line.moves)
    }

    private static func entry(_ slip: Slip, _ reading: Reading, _ lines: [ScoredLine]) -> Entry {
        let text = reading.text
        return Entry(
            game: slip.game, ply: slip.ply, fen: slip.position.fen, played: slip.played.uci, summary: text.summary,
            lines: lines.map { line in
                let score = switch line.score {
                case .centipawns(let value): "\(value)"
                case .mate(let moves): "#\(moves)"
                }
                return Entry.Line(score: score, moves: line.moves.map(\.uci))
            },
            facts: zip(reading.facts, text.points).map { fact, sentence in
                Entry.Claim(kind: fact.kind.rawValue, side: fact.side == .white ? "white" : "black",
                            square: fact.square.name, sentence: sentence)
            },
            moves: reading.moves.map { "\($0)" }, playedKind: reading.played.map { "\($0)" },
            deeds: zip(reading.deeds, text.deeds).map { deed, sentence in
                let detail = switch deed {
                case .bringsOut(_, let from): from.name
                case .takesFile(let file): String(Square(file: file, rank: 0).name.prefix(1))
                case .breaks(let move): move.uci
                case .pushesPasser(let square): square.name
                case .trades(let own, let theirs): "\(own) \(theirs)"
                case .gainsSpace, .kingComes, .closesIn: ""
                }
                return Entry.Deed(name: deed.name, detail: detail, sentence: sentence)
            })
    }
}
