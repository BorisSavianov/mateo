import BoardUI
import GameSession
import Storage
import Testing
@testable import MateoTest

@MainActor @Suite struct ClockModelTests {
    @Test func itRunsOutAndTellsOnce() async throws {
        let model = ClockModel(ChessClock(control: TimeControl("1+0")!))
        var heard: [[BoardSound]] = [], changes = 0
        model.hear = { heard.append($0) }
        model.onChange = { changes += 1 }
        model.press(.far)
        #expect(model.far.text == "1.0")
        let end = ContinuousClock.now + .seconds(5)
        while model.clock.phase != .over(.near), .now < end { try await Task.sleep(for: .milliseconds(10)) }
        #expect(model.clock.phase == .over(.near) && model.near.text == "0.0")
        #expect(heard == [[.setDown], [.gameOver]] && changes == 2)
        model.reset()
        #expect(model.clock.phase == .ready && model.near.text == "1.0")
    }

    @Test func theTimesAreKept() throws {
        let clock = try #require(ChessClock(control: TimeControl("300+3")!, left: [120_500, 90_000], moves: [14, 13], turn: .far))
        #expect(ClockModel.clock(ClockModel(clock).json) == clock)
        let fresh = ChessClock(control: TimeControl("5400+30")!)
        #expect(ClockModel.clock(ClockModel(fresh).json) == fresh)
        #expect(ClockModel.clock(nil) == nil && ClockModel.clock(.string("x")) == nil)
        #expect(ClockModel.clock(try JSON(#"{"clock": "300+3", "left": "no"}"#.data(using: .utf8)!)) == ChessClock(control: TimeControl("300+3")!))
    }
}
