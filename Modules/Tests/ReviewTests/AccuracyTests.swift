import ChessCore
import Testing

@testable import Review

@Suite struct AccuracyTests {
    /// Knights out and back, so that nothing else happens.
    func shuffle(_ count: Int) -> String {
        (0..<count).map { ["g1f3", "g8f6", "f3g1", "f6g8"][$0 % 4] }.joined(separator: " ")
    }

    func accuracy(halfMoves: Int) throws -> Accuracy? {
        try GameReview(input(shuffle(halfMoves), chances: Array(repeating: 50, count: halfMoves + 1))).accuracy
    }

    @Test func isHiddenBelowTenMovesForEitherSide() throws {
        #expect(try accuracy(halfMoves: 19) == nil)
        #expect(try accuracy(halfMoves: 0) == nil)
        let shown = try #require(try accuracy(halfMoves: 20))
        #expect(abs(shown.white - 100) < 0.001 && abs(shown.black - 100) < 0.001, "\(shown)")
    }
}

@Suite struct KeyMomentTests {
    func moments(_ labels: [MoveLabel?], losses: [Double]? = nil) -> [Int] {
        GameReview.keyMoments(labels: labels, losses: losses ?? labels.map { _ in 0 })
    }

    @Test func takesEveryPraiseAndMissedWinThenTheHeaviestSlips() {
        let labels: [MoveLabel?] = [.best, .mistake, .strong, .inaccuracy, .blunder, .opening, .brilliant, .missedWin, nil]
        #expect(moments(labels) == [2, 3, 5, 7, 8])
    }

    @Test func stopsAtTwelve() {
        // Fifteen slips, each heavier than the one before, after two praised moves.
        let labels: [MoveLabel?] = [.strong, .brilliant] + Array(repeating: .blunder, count: 15)
        let losses = [0.0, 0] + (0..<15).map { 20 + Double($0) }
        #expect(moments(labels, losses: losses) == [1, 2] + Array(8...17))
        #expect(moments(Array(repeating: .strong, count: 14)) == Array(1...12))
    }

    @Test func equalSlipsGoInTheOrderOfTheGame() {
        let labels: [MoveLabel?] = Array(repeating: .mistake, count: 14)
        #expect(moments(labels, losses: Array(repeating: 12, count: 14)) == Array(1...12))
    }

    @Test func fallsBackOnTheThreeLargestInaccuracies() {
        let labels: [MoveLabel?] = [.inaccuracy, .best, .inaccuracy, .inaccuracy, .inaccuracy, .opening]
        #expect(moments(labels, losses: [6, 0, 9, 5, 8, 0]) == [1, 3, 5])
        #expect(moments([.best, nil]) == [])
    }
}
