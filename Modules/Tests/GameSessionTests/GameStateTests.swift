import ChessCore
import GameSession
import Testing

func ms(_ value: Int) -> Duration { .milliseconds(value) }

@Suite struct GameStateTests {
    static let tenMinutes = TimeControl(base: 600, increment: 0)!

    /// Plays moves, each taking the given time after the one before.
    static func played(_ moves: [(String, Int)], control: TimeControl? = tenMinutes, start: Position = .start) throws -> (GameState, Int) {
        var state = GameState(start: start, control: control), time = 0
        state.resume(at: ms(0))
        for (move, used) in moves {
            time += used
            try state.play(#require(Move(uci: move)), at: ms(time))
        }
        return (state, time)
    }

    /// The worked example in section 19 of the data reference.
    @Test func givesTheExampleInTheDataReference() throws {
        var (state, time) = try Self.played([("e2e4", 5000), ("e7e5", 1300), ("d1h5", 4800), ("b8c6", 4600), ("h5f7", 5800), ("e8f7", 2300)])
        state.takeBack(2, at: ms(time + 900))
        time += 900
        for (move, used) in [("f1c4", 8200), ("g8f6", 5800), ("h5f7", 2500)] {
            time += used
            try state.play(#require(Move(uci: move)), at: ms(time))
        }
        #expect(state.logText == "e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate")
        #expect(state.left == [600000, 598700, 595200, 594100, 589400, 591800, nil, 587000, 588300, 584500, nil])
        #expect(state.clocks(at: ms(time + 60000)) == Clocks(white: 584500, black: 588300))
        #expect(state.game.outcome == Outcome(.white, .checkmate))
    }

    @Test func theFirstMoveIsFreeAndBringsNoIncrement() throws {
        let control = TimeControl(base: 60, increment: 2)!
        var state = GameState(control: control)
        state.resume(at: ms(0))
        #expect(state.deadline == nil)
        try state.play(Move(uci: "e2e4")!, at: ms(90_000))
        #expect(state.left == [60_000])
        #expect(state.clocks(at: ms(91_000)) == Clocks(white: 60_000, black: 59_000))
        try state.play(Move(uci: "e7e5")!, at: ms(93_000))
        #expect(state.left == [60_000, 59_000])
        try state.play(Move(uci: "g1f3")!, at: ms(94_000))
        #expect(state.left == [60_000, 59_000, 61_000])
    }

    @Test func leavingStopsTheClockAndComingBackGoesOn() throws {
        var (state, time) = try Self.played([("e2e4", 0), ("e7e5", 1000)])
        state.pause(at: ms(time + 3000))
        #expect(state.isPaused)
        #expect(state.deadline == nil)
        #expect(state.clocks(at: ms(time + 900_000)) == Clocks(white: 597_000, black: 599_000))
        #expect(throws: GameState.EventError.paused) { try state.play(Move(uci: "g1f3")!, at: ms(time + 900_000)) }
        state.resume(at: ms(time + 900_000))
        try state.play(Move(uci: "g1f3")!, at: ms(time + 901_000))
        #expect(state.left.last == 596_000)
    }

    @Test func pausingOrResumingTwiceChangesNothing() throws {
        var (state, time) = try Self.played([("e2e4", 0)])
        state.resume(at: ms(time + 1000))
        state.pause(at: ms(time + 2000))
        state.pause(at: ms(time + 5000))
        #expect(state.clocks(at: ms(time + 9000)) == Clocks(white: 600_000, black: 598_000))
    }

    @Test func aTakebackToTheStartGivesBothFullTimes() throws {
        var (state, time) = try Self.played([("e2e4", 0), ("e7e5", 7000)])
        state.takeBack(2, at: ms(time + 4000))
        #expect(state.clocks(at: ms(time + 50_000)) == Clocks(white: 600_000, black: 600_000))
        #expect(state.game.moves.isEmpty)
        #expect(state.logText == "e2e4 e7e5 <2")
        #expect(state.deadline == nil)
    }

    @Test func aTakebackOfMoreThanThereIsDoesNothing() throws {
        var (state, time) = try Self.played([("e2e4", 0)])
        state.takeBack(2, at: ms(time))
        #expect(state.logText == "e2e4")
    }

    @Test func aTakebackForgetsRepetitionsItRemoved() throws {
        let shuffle = ["g1f3", "g8f6", "f3g1", "f6g8"].map { ($0, 100) }
        var (state, time) = try Self.played(shuffle + shuffle.dropLast())
        state.takeBack(2, at: ms(time))
        #expect(state.game.moves.count == 5)
        for (index, move) in ["g8f6", "f3g1"].enumerated() {
            try state.play(Move(uci: move)!, at: ms(time + index))
            #expect(state.game.outcome == nil)
        }
        try state.play(Move(uci: "f6g8")!, at: ms(time + 2))
        #expect(state.game.outcome == Outcome(.draw, .repetition))
    }

    @Test func timeRunsOutExactlyAtZero() throws {
        var (state, time) = try Self.played([("e2e4", 0)])
        #expect(state.deadline == ms(time + 600_000))
        let early = state.expire(at: ms(time + 599_999))
        #expect(!early)
        let ranOut = state.expire(at: ms(time + 600_000))
        #expect(ranOut)
        #expect(state.logText == "e2e4 1-0:time")
        #expect(state.left == [600_000, nil])
        #expect(state.clocks(at: ms(time + 700_000)) == Clocks(white: 600_000, black: 0))
    }

    @Test func aMoveAfterTheTimeRanOutLoses() throws {
        var (state, time) = try Self.played([("e2e4", 0)])
        #expect(throws: GameState.EventError.over) { try state.play(Move(uci: "e7e5")!, at: ms(time + 600_001)) }
        #expect(state.game.outcome == Outcome(.white, .time))
    }

    @Test func timeAgainstALoneKingIsADraw() throws {
        let start = try Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
        var (state, time) = try Self.played([("e2e4", 0), ("e8e7", 100)], start: start)
        let ranOut = state.expire(at: ms(time + 600_000))
        #expect(ranOut)
        #expect(state.logText == "e2e4 e8e7 1/2-1/2:time-material")
    }

    @Test func resigningCountsTheRunningTime() throws {
        var (state, time) = try Self.played([("e2e4", 0), ("e7e5", 1000)])
        state.resign(.white, at: ms(time + 2500))
        #expect(state.logText == "e2e4 e7e5 0-1:resignation")
        #expect(state.clocks(at: ms(time + 9999)) == Clocks(white: 597_500, black: 599_000))
    }

    @Test func aFinishedGameTakesNoMoreEvents() throws {
        var (state, time) = try Self.played([("e2e4", 0), ("e7e5", 1000)])
        state.resign(.white, at: ms(time))
        let before = state.logText
        state.takeBack(2, at: ms(time)); state.resign(.black, at: ms(time)); _ = state.expire(at: ms(time + 9_000_000))
        #expect(throws: GameState.EventError.over) { try state.play(Move(uci: "g1f3")!, at: ms(time)) }
        #expect(state.logText == before)
        #expect(state.left.count == 3)
    }

    @Test func anIllegalMoveChangesNothing() throws {
        var (state, time) = try Self.played([("e2e4", 0)])
        let before = state
        #expect(throws: GameState.EventError.illegal) { try state.play(Move(uci: "e7e4")!, at: ms(time + 10)) }
        #expect(state == before)
    }

    @Test func withoutAClockNothingIsTimed() throws {
        let (state, time) = try Self.played([("e2e4", 0), ("e7e5", 1000)], control: nil)
        #expect(state.left == [nil, nil])
        #expect(state.clocks(at: ms(time)) == nil)
        #expect(state.deadline == nil)
    }
}

@Suite struct GameStateRestoringTests {
    @Test func anUnfinishedGameComesBackStopped() throws {
        var state = try GameState(control: TimeControl("600+5"), log: "e2e4 e7e5 g1f3 <1", left: [600_000, 603_000, 601_000, nil],
                                  now: Clocks(white: 590_000, black: 603_000))
        #expect(state.isPaused)
        #expect(state.game.moves.map(\.uci) == ["e2e4", "e7e5"])
        #expect(state.clocks(at: ms(5)) == Clocks(white: 590_000, black: 603_000))
        state.resume(at: ms(1000))
        try state.play(Move(uci: "g1f3")!, at: ms(2000))
        #expect(state.left.last == 594_000)
        #expect(state.logText == "e2e4 e7e5 g1f3 <1 g1f3")
    }

    @Test(arguments: [
        ("e2e4 e2e4", [600_000, 1]), ("e2e4 <2", [600_000, nil]), ("e2e4 hello", [600_000, nil]), ("e2e4", []),
        ("e2e4 0-1:resignation e7e5", [600_000, nil, 1]), ("e2e4", [nil]), ("e2e4 <1", [600_000, 600_000]), ("e2e4", [-1]),
        ("f2f3 e7e5 g2g4 d8h4 1-0:checkmate", [600_000, 1, 1, 1, nil]), ("e2e4 1-0:checkmate", [600_000, nil]),
    ] as [(String, [Int?])]) func aDamagedLogIsRefused(log: String, left: [Int?]) {
        #expect(throws: GameState.RestoreError.self) {
            try GameState(control: TimeControl("600+0"), log: log, left: left, now: Clocks(white: 1, black: 1))
        }
    }

    @Test func aFinishedGameComesBackFinished() throws {
        let state = try GameState(control: nil, log: "f2f3 e7e5 g2g4 d8h4 0-1:checkmate", left: [nil, nil, nil, nil, nil], now: nil)
        #expect(state.game.outcome == Outcome(.black, .checkmate))
        #expect(try GameState(control: nil, log: "e2e4 0-1:other", left: [nil, nil], now: nil).game.outcome == Outcome(.black, .other))
    }

    /// 1,000 random games with takebacks, breaks and resignations. The clocks are worked out a second time, from
    /// the used times alone, and every saved state must read back as the same game.
    @Test func randomGamesKeepTheirTimesAndReadBack() throws {
        var random = SeededRandom(seed: 20261226)
        for _ in 0..<1000 {
            let control = [TimeControl("60+0"), TimeControl("180+2"), TimeControl("900+10"), nil].randomElement(using: &random)!
            var state = GameState(control: control), time = 0
            state.resume(at: ms(0))
            var expected = [Clocks(white: (control?.base ?? 0) * 1000, black: (control?.base ?? 0) * 1000)]
            var spent = 0
            for _ in 0..<Int.random(in: 1...60, using: &random) where state.game.outcome == nil {
                let used = Int.random(in: 0...3000, using: &random)
                time += used
                if state.game.moves.count > 0 { spent += used }
                switch Int.random(in: 0..<20, using: &random) {
                case 0 where state.game.moves.count >= 2:
                    guard !Self.isOut(expected.last!, state, spent) else { fallthrough }
                    state.takeBack(2, at: ms(time)); expected.removeLast(2); spent = 0
                case 1:
                    state.pause(at: ms(time)); time += 50_000; state.resume(at: ms(time))
                default:
                    guard state.game.outcome == nil, let move = state.game.position.legalMoves().randomElement(using: &random) else { break }
                    let side = state.game.position.sideToMove, first = state.game.moves.isEmpty
                    if control != nil, Self.isOut(expected.last!, state, spent) {
                        #expect(throws: GameState.EventError.over) { try state.play(move, at: ms(time)) }
                        break
                    }
                    try state.play(move, at: ms(time))
                    var next = expected.last!
                    if !first, let control { next[side] += control.increment * 1000 - spent }
                    expected.append(next); spent = 0
                }
                if state.game.outcome == nil, control != nil, !Self.isOut(expected.last!, state, spent) {
                    var now = expected.last!
                    now[state.game.position.sideToMove] -= spent
                    try #require(state.clocks(at: ms(time)) == now)
                }
                // Reading back plays the whole game again, so not after every event.
                guard state.game.outcome != nil || Int.random(in: 0..<10, using: &random) == 0 else { continue }
                let back = try GameState(control: control, log: state.logText, left: state.left, now: state.clocks(at: ms(time)))
                try #require(back.game == state.game)
                try #require(back.clocks(at: ms(0)) == state.clocks(at: ms(time)))
            }
        }
    }

    static func isOut(_ clocks: Clocks, _ state: GameState, _ spent: Int) -> Bool {
        state.control != nil && !state.game.moves.isEmpty && clocks[state.game.position.sideToMove] <= spent
    }
}

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
