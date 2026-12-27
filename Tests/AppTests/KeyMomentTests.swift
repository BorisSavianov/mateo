import BoardUI
import ChessCore
import Foundation
@testable import MateoTest
@testable import Review
@testable import Storage
import Testing

private func moves(_ text: String) -> [Move] { text.split(separator: " ").map { Move(uci: String($0))! } }

@Suite struct ExplanationTests {
    private func slip(_ fen: String, _ move: String, before: Score, after: Score?, best: String, reply: String) throws -> Explanation {
        let position = try Position(fen: fen)
        return Explanation(try #require(Explain.slip(position, moves(move)[0], before: before, after: after, best: moves(best), reply: moves(reply))))
    }

    /// The sentences would give the fork away, so before the answer only the summary is there.
    @Test func aMissedChanceKeepsItsAnswer() throws {
        let fork = try slip("r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1", "e1e2", before: .centipawns(500), after: .centipawns(0),
                            best: "b5c7 e8d7 c7a8 d7c6", reply: "e8e7 e2e3")
        #expect(fork.givesItAway)
        #expect(fork.shown(answered: false).points.isEmpty && fork.shown(answered: false).notes == nil)
        let told = fork.shown(answered: true)
        #expect(told.points.count == 3)
        #expect(told.notes?.arrows == moves("b5c7"))
        #expect(told.notes?.numbers == [Square("c7")!: 1, Square("e8")!: 2, Square("a8")!: 3])
    }

    @Test func aLossShowsTheAnswerToTheMove() throws {
        // The rook steps to a square a pawn attacks.
        let loss = try slip("4k3/8/2p5/8/8/8/3R4/4K3 w - - 0 1", "d2d5", before: .centipawns(400), after: .centipawns(-200),
                            best: "d2d3 e8e7 e1e2 e7f7", reply: "c6d5 e1d2 e8d7 d2d3")
        #expect(!loss.givesItAway && loss.summary == "Loses a rook.")
        #expect(loss.shown(answered: false).notes?.arrows == moves("c6d5"))
        #expect(loss.shown(answered: false).notes?.numbers[Square("d5")!] != nil)
    }

    @Test(arguments: [(111, "About 1 in 9 players at your level find this move."), (3, "Fewer than 1 in 100 players at your level find this move."),
                      (333, "About 1 in 3 players at your level find this move."), (500, "About half the players at your level find this move."),
                      (420, "About half the players at your level find this move."), (419, "About 1 in 3 players at your level find this move."),
                      (1000, "Nearly all players at your level find this move."), (10, "About 1 in 100 players at your level find this move.")])
    func howOften(found: Int, words: String) { #expect(HowOften.words(found, best: false, yours: true) == words) }

    @Test func howOftenTheOtherSide() {
        #expect(HowOften.words(250, best: true, yours: false) == "About 1 in 4 players at this level find the best move.")
    }
}

@MainActor @Suite struct BetterMoveTests {
    /// Black has just played e5, and White's best is taken to be Nf3.
    private nonisolated static let moment = BetterMove.Moment(before: moves("e2e4 e7e5").reduce(.start) { $0.applying($1) }, played: moves("d1h5")[0],
                                                  line: moves("g1f3 b8c6 f1b5"), best: .centipawns(30))

    private func trial(_ scores: [String: Score] = [:]) -> BetterMove {
        let board = BoardController()
        let trial = BetterMove(board: board, pace: .milliseconds(2)) { position in
            for (move, score) in scores where Self.moment.before.applying(moves(move)[0]) == position { return score }
            throw CancellationError()
        }
        board.onPlay = { trial.tried($0) }
        trial.begin(Self.moment)
        return trial
    }

    private func press(_ trial: BetterMove, _ move: String) {
        for square in [moves(move)[0].from, moves(move)[0].to] {
            trial.board.touchBegan(on: square, at: .zero)
            trial.board.touchEnded(on: square)
        }
    }

    @Test func theBestMoveNeedsNoSearch() async {
        let trial = trial()
        #expect(trial.state == .trying && trial.board.game.position == Self.moment.before)
        press(trial, "g1f3")
        #expect(trial.state == .right(moves("g1f3")[0]) && trial.isAnswered)
        #expect(trial.words == "Nf3 is the best move.")
    }

    @Test func aMoveThatLosesLittleCounts() async {
        let trial = trial(["f1c4": .centipawns(10)])
        press(trial, "f1c4")
        #expect(trial.state == .checking)
        await trial.settled()
        #expect(trial.words == "Bc4 is good. The best move is Nf3.")
    }

    /// Thirty hundredths against minus thirty is 5.5 points of the winning chance.
    @Test func aMoveThatLosesFivePointsGoesBack() async {
        let trial = trial(["f2f4": .centipawns(-30)])
        press(trial, "f2f4")
        while trial.state == .checking { await trial.settled() }
        #expect(trial.state == .wrong(moves("f2f4")[0]) && trial.words == "f4 isn't it. Try again.")
        await trial.settled()
        #expect(trial.board.game.position == Self.moment.before)
        // And you can go on trying.
        press(trial, "g1f3")
        #expect(trial.isAnswered)
    }

    @Test func thePlayedMoveIsNoAnswer() async {
        let trial = trial()
        press(trial, "d1h5")
        #expect(trial.words == "Qh5 is the move that was played. Try another.")
        await trial.settled()
        #expect(trial.board.game.position == Self.moment.before)
    }

    @Test func anEngineThatCantAnswerSaysSo() async {
        let trial = trial()
        press(trial, "a2a3")
        while trial.state == .checking { await trial.settled() }
        #expect(trial.state == .failed)
        await trial.settled()
        press(trial, "g1f3")
        #expect(trial.isAnswered)
    }

    @Test func showingPlaysTheLine() async {
        let trial = trial()
        trial.show(Self.moment.line, from: Self.moment.before)
        await trial.settled()
        #expect(trial.board.game.moves == Self.moment.line)
        #expect(trial.board.movers.isEmpty && trial.isAnswered)
    }

    /// Leaving the moment while a line plays or a move is checked changes nothing afterwards.
    @Test func stopping() async throws {
        let trial = trial(["f1c4": .centipawns(10)])
        press(trial, "f1c4")
        trial.stop()
        try await Task.sleep(for: .milliseconds(20))
        #expect(trial.state == .off && trial.words == nil)
    }
}

@MainActor @Suite struct EngineLinesTests {
    private nonisolated static let line = [ScoredLine(score: .centipawns(20), moves: moves("e2e4"))]

    @Test func onlyThePositionYouStayOnIsSearched() async {
        let asked = Asked()
        let lines = EngineLines(rest: .milliseconds(30)) { await asked.add($0); return Self.line }
        var position = Position.start
        for move in moves("e2e4 e7e5 g1f3") {
            position = position.applying(move)
            lines.follow(position)
        }
        #expect(lines.state == .searching)
        await lines.settled()
        #expect(lines.lines == Self.line)
        #expect(await asked.positions == [position])
        lines.follow(position) // the same again asks nothing
        await lines.settled()
        #expect(await asked.positions.count == 1)
        lines.follow(nil)
        #expect(lines.state == .off)
        lines.follow(position)
        await lines.settled()
        #expect(lines.lines == Self.line)
    }

    @Test func aFinishedGameHasNone() throws {
        let lines = EngineLines { _ in Self.line }
        lines.follow(moves("f2f3 e7e5 g2g4 d8h4").reduce(.start) { $0.applying($1) })
        #expect(lines.state == .over)
    }

    private actor Asked {
        var positions: [Position] = []
        func add(_ position: Position) { positions.append(position) }
    }
}

@MainActor @Suite struct LineWalkTests {
    /// A game of four half-moves with 2.Nf3 (Nc6 or Nf6) and 2.Nc3 beside it.
    private func walk() throws -> LineWalk {
        var game = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: ComputerPlayer(setting: 1067, label: 1000))
        game.set("log", .string("e2e4 e7e5 f1c4 g8f6 1-0:resignation"))
        game.set("pgn", .object(["text": .string("1. e4 e5 2. Bc4 (2. Nf3 Nc6 (2... Nf6 3. d4) 3. Bb5) (2. Nc3) 2... Nf6 1-0")]))
        return LineWalk(start: .start, moves: moves("e2e4 e7e5 f1c4 g8f6"), variations: Variations(game))
    }

    @Test func steppingFollowsTheGameAndThenALine() throws {
        let walk = try walk()
        for _ in 0..<9 { walk.step(1) }
        #expect(walk.place == 4 && !walk.canStepOn)
        walk.go(along: moves("e2e4 e7e5 g1f3"))
        #expect(walk.place == 2 && walk.branch == moves("g1f3"))
        walk.step(1)
        #expect(walk.path == moves("e2e4 e7e5 g1f3 b8c6"))
        #expect(walk.game.moves == moves("b8c6") && walk.game.position == walk.position)
        for _ in 0..<3 { walk.step(-1) }
        #expect(walk.path == moves("e2e4"))
    }

    @Test func aMoveOfYoursStartsALine() throws {
        let walk = try walk()
        var changes: [LineWalk.Change] = []
        walk.onChange = { changes.append($0) }
        walk.play(moves("e2e4")[0]) // the game's own
        #expect(walk.place == 1 && !walk.isInBranch && changes.isEmpty)
        walk.play(moves("c7c5")[0])
        #expect(changes == [.added(moves("e2e4 c7c5"))])
        walk.go(to: 2)
        walk.play(moves("g1f3")[0]) // already there
        #expect(changes.count == 1 && walk.isInBranch)
        walk.play(moves("a2a3")[0]) // Black is to move
        #expect(walk.branch == moves("g1f3"))
    }

    @Test func removingLeavesTheLine() throws {
        let walk = try walk()
        var changes: [LineWalk.Change] = []
        walk.onChange = { changes.append($0) }
        walk.go(along: moves("e2e4 e7e5 g1f3 b8c6"))
        walk.remove(moves("e2e4 e7e5 g1f3"))
        #expect(walk.path == moves("e2e4 e7e5") && changes == [.removed(moves("e2e4 e7e5 g1f3"))])
    }

    @Test func rowsAreWrittenUnderTheirMove() throws {
        let walk = try walk()
        let rows = walk.rows(at: 2)
        #expect(rows.map(\.moves) == [moves("g1f3 b8c6 f1b5"), moves("g8f6 d2d4"), moves("b1c3")])
        #expect(rows.map(\.depth) == [0, 1, 0])
        #expect(rows[1].before == moves("e2e4 e7e5 g1f3"))
        #expect(walk.rows(at: 1).isEmpty)
    }
}
