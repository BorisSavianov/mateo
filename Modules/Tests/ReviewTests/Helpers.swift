import ChessCore
import Foundation
import Testing

@testable import Review

/// The score that gives White this winning chance, to the nearest hundredth of a pawn.
func score(_ chance: Double) -> Score {
    if chance >= 100 { return .mate(1) }
    if chance <= 0 { return .mate(-1) }
    return .centipawns(Int((-log(100 / chance - 1) / 0.00368208).rounded()))
}

func move(_ uci: String) -> Move { Move(uci: uci)! }

func moves(_ text: String) -> [Move] { text.split(separator: " ").map { move(String($0)) } }

/// A game with its figures. `chances` and `second` are White's winning chances, one for each position; a missing
/// second equals the best. `best` names the engine's first choice at each position: "=" is the move played, and
/// anything left out is some other move.
func input(_ played: String, from fen: String? = nil, chances: [Double], second: [Double?] = [], best: [String] = [],
           found: [Int] = [], deep: [Int: [ScoredLine]] = [:]) throws -> ReviewInput {
    let start = try fen.map { try Position(fen: $0) } ?? .start
    let played = moves(played)
    var position = start
    var scores: [PositionScore?] = [], lines: [[Move]] = []
    for index in 0...played.count {
        let legal = position.legalMoves()
        let named = index < best.count ? best[index] : ""
        let other = legal.first { index == played.count || $0 != played[index] } ?? legal.first
        let first = named == "=" ? played[index] : Move(uci: named) ?? other
        lines.append(first.map { [$0] } ?? [])
        let next = index < second.count ? second[index] : nil
        scores.append(legal.isEmpty ? nil : PositionScore(
            best: score(chances[index]), second: legal.count > 1 ? score(next ?? chances[index]) : nil))
        if index < played.count { position = position.applying(played[index]) }
    }
    return ReviewInput(start: start, moves: played, scores: scores, lines: lines,
                       found: found.isEmpty ? Array(repeating: 500, count: played.count) : found, secondPass: deep)
}

func labels(_ input: ReviewInput, opening: (Position) -> Bool = { _ in false }) throws -> [MoveLabel?] {
    try GameReview(input, inOpeningList: opening).moves.map(\.label)
}

/// Second-pass lines, best first, each given as White's winning chance and its first move.
func deep(_ lines: (Double, String)...) -> [ScoredLine] {
    lines.map { ScoredLine(score: score($0.0), moves: [move($0.1)]) }
}
