import BoardUI
import ChessCore
import Foundation
@testable import MateoTest
@testable import Review
import Testing

private func moves(_ text: String) -> [Move] { text.split(separator: " ").map { Move(uci: String($0))! } }

@Suite struct HintLadderTests {
    private static let fork = "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1"

    @Test func theIdeaComesFirstThenThePieceThenTheSquare() throws {
        let position = try Position(fen: Self.fork)
        var ladder = try #require(HintLadder(position, line: moves("b5c7 e8d7 c7a8 d7c6")))
        #expect(ladder.rung == 1 && ladder.boardHint == nil && ladder.words(in: position) == "Look for a fork.")
        ladder.climb()
        #expect(ladder.boardHint == .init(from: Square("b5")!) && ladder.words(in: position) == "Try the knight on b5")
        ladder.climb()
        #expect(ladder.boardHint == .init(from: Square("b5")!, to: Square("c7")!))
        ladder.climb()
        #expect(ladder.rung == 3)
    }

    @Test func aPuzzlesOwnThemeIsUsedWhereItHasAName() throws {
        let position = try Position(fen: Self.fork)
        #expect(HintLadder(position, line: moves("b5c7"), theme: "fork")?.idea == "Theme: Fork.")
        #expect(HintLadder(position, line: moves("b5c7"), theme: "mateIn1")?.idea == "Look for a check.")
    }

    @Test func thereIsNoHintWithoutALegalMove() throws {
        let position = try Position(fen: Self.fork)
        #expect(HintLadder(position, line: []) == nil && HintLadder(position, line: moves("e1e8")) == nil)
    }

    @Test func theButtonSaysWhatComesNext() {
        #expect((0...3).map { HintLadder.button(after: $0).map { String(localized: $0) } }
            == ["Hint", "Show the piece", "Show the square", nil])
    }

    @Test func everyPatternHasItsOwnSentence() {
        let sentences = Reason.Pattern.allCases.map { CoachWording.idea(.pattern($0)) }
        #expect(Set(sentences).count == sentences.count && sentences.allSatisfy { !$0.isEmpty })
    }

    @Test func aTriedMoveIsNamedAndHeldAgainstTheOnePlayed() throws {
        let position = Position.start
        let tried = TriedMove(position, moves("g1f3")[0], best: ScoredLine(score: .centipawns(30), moves: moves("e2e4")),
                              after: ScoredLine(score: .centipawns(25), moves: moves("d7d5")), played: (moves("a2a3")[0], 40))
        #expect(CoachWording.title(tried, before: position) == "Nf3 is a good move")
        #expect(CoachWording.comparison(tried, played: moves("a2a3")[0], before: position) == "Better than a3, which was played.")
        #expect(CoachWording.comparison(tried, played: moves("g1f3")[0], before: position) == "It's the move that was played.")
    }
}

@MainActor @Suite struct TriedJudgeTests {
    private func judge() -> TriedJudge {
        TriedJudge { position in
            guard let first = position.legalMoves().first else { throw CancellationError() }
            // Level before any move, and three pawns down for White once a move is made.
            return ScoredLine(score: .centipawns(position == .start ? 0 : -300), moves: [first])
        }
    }

    @Test func theMoveIsNamedFromBothPositions() async throws {
        let judge = judge()
        judge.follow(.start, moves("g1f3")[0])
        await judge.settled()
        let judged = try #require(judge.judged)
        #expect(judged.before == .start && judged.tried.name == .blunder)
    }

    @Test func steppingAwayLeavesNothing() async {
        let judge = judge()
        judge.follow(.start, moves("g1f3")[0])
        judge.follow(nil, nil)
        await judge.settled()
        #expect(judge.judged == nil)
        judge.follow(.start, moves("e1e8")[0])
        await judge.settled()
        #expect(judge.judged == nil)
    }
}
