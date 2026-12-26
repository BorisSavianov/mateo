import GameSession
import Testing

@Suite struct ChessClockTests {
    static func clock(_ notation: String = "300+0") -> ChessClock { ChessClock(control: TimeControl(notation)!) }

    static func press(_ clock: inout ChessClock, _ player: ChessClock.Player, _ time: Duration, _ counts: Bool, _ place: SourceLocation = #_sourceLocation) {
        let did = clock.press(player, at: time)
        #expect(did == counts, sourceLocation: place)
    }

    @Test func theFirstPressStartsTheOtherSide() {
        var clock = Self.clock()
        #expect(clock.phase == .ready && clock.milliseconds(.near, at: .seconds(99)) == 300_000)
        Self.press(&clock, .far, .seconds(10), true)
        #expect(clock.phase == .running(.near) && clock.moves == [0, 0])
        #expect(clock.milliseconds(.near, at: .seconds(15)) == 295_000 && clock.milliseconds(.far, at: .seconds(15)) == 300_000)
        Self.press(&clock, .far, .seconds(15), false) // it isn't their turn
        Self.press(&clock, .near, .seconds(20), true)
        #expect(clock.phase == .running(.far) && clock.moves == [1, 0])
    }

    @Test func aPauseStopsBothAndTheSamePlayerGoesOn() {
        var clock = Self.clock()
        clock.press(.far, at: .zero)
        clock.pause(at: .seconds(5))
        clock.pause(at: .seconds(50))
        #expect(clock.phase == .paused(.near) && clock.milliseconds(.near, at: .seconds(100)) == 295_000 && clock.deadline == nil)
        Self.press(&clock, .far, .seconds(100), false)
        Self.press(&clock, .near, .seconds(100), true)
        #expect(clock.phase == .running(.near) && clock.moves == [0, 0])
        #expect(clock.milliseconds(.near, at: .seconds(101)) == 294_000)
    }

    @Test func atZeroBothStop() {
        var clock = Self.clock("10+5")
        clock.press(.far, at: .zero)
        #expect(clock.deadline == .seconds(10))
        #expect(clock.milliseconds(.near, at: .microseconds(9_999_500)) == 1) // not zero yet
        Self.press(&clock, .near, .seconds(12), false) // too late, although nobody looked in between
        #expect(clock.phase == .over(.near) && clock.milliseconds(.near, at: .seconds(12)) == 0 && clock.milliseconds(.far, at: .seconds(12)) == 10_000)
        Self.press(&clock, .far, .seconds(13), false)
        #expect(!clock.isUnderWay)
        clock.pause(at: .seconds(14))
        #expect(clock.phase == .over(.near))
    }

    /// F33: an hour with 200 presses, added seconds and a pause. Compared with times added up in whole nanoseconds.
    @Test func anHourWithTwoHundredPresses() {
        var random = SplitMix(seed: 33), clock = Self.clock("3600+10")
        var left: [Int64] = [3_600_000_000_000, 3_600_000_000_000], now: Int64 = 1_234_567_891
        clock.press(.far, at: .nanoseconds(now))
        var player = ChessClock.Player.near
        for press in 0..<200 {
            let used = Int64(random.next() % 36_000_000_000)
            if press == 77 {
                clock.pause(at: .nanoseconds(now + used / 2))
                now += 600_000_000_123
                clock.press(player, at: .nanoseconds(now + used / 2))
            }
            now += used
            Self.press(&clock, player, .nanoseconds(now), true)
            left[player.rawValue] += 10_000_000_000 - used
            player = player.other
        }
        #expect(clock.moves == [100, 100] && now > 4_000_000_000_000)
        for player in ChessClock.Player.allCases {
            #expect(clock.left(player, at: .nanoseconds(now)) == .nanoseconds(left[player.rawValue]))
        }
    }

    @Test func aKeptClockComesBackPaused() throws {
        let control = try #require(TimeControl("300+3"))
        let clock = try #require(ChessClock(control: control, left: [120_500, 90_000], moves: [14, 13], turn: .far))
        #expect(clock.phase == .paused(.far) && clock.milliseconds(.near, at: .zero) == 120_500 && clock.moves == [14, 13])
        #expect(ChessClock(control: control, left: [0, 90_000], moves: [14, 13], turn: .near)?.phase == .over(.near))
        #expect(ChessClock(control: control, left: [1, 2], moves: [0, 0], turn: nil) == ChessClock(control: control))
        #expect(ChessClock(control: control, left: [1], moves: [0, 0], turn: .near) == nil)
        #expect(ChessClock(control: control, left: [-5, 2], moves: [0, 0], turn: .near) == nil)
        #expect(ChessClock(control: control, left: [5, 0], moves: [0, 0], turn: .near) == nil)
    }
}

private struct SplitMix: RandomNumberGenerator {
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
