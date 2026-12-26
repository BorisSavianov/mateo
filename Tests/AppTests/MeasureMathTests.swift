import Foundation
import Testing
@testable import MateoTest

@Suite struct MeasureMathTests {
    static let period = 1.0 / 60

    static func log(_ ticks: [Double]) -> FrameLog {
        var log = FrameLog()
        for tick in ticks { log.tick(at: tick * period, period: period) }
        return log
    }

    @Test func refreshesOnTimeCarryNoDelay() {
        let log = Self.log([0, 1, 2, 3])
        #expect(log.latePerSecond == 0)
        #expect(abs(log.longestGap - Self.period) < 1e-9)
    }

    @Test func aMissedRefreshIsCounted() {
        // One refresh missed in 60: 16.7 ms of delay in one second.
        let log = Self.log([0, 1] + (3...60).map(Double.init))
        #expect(abs(log.latePerSecond - Self.period) < 1e-9)
        #expect(abs(log.longestGap - 2 * Self.period) < 1e-9)
    }

    @Test func percentiles() {
        let values = (1...100).map(Double.init).shuffled()
        #expect(Stats.percentile(values, 0.5) == 50)
        #expect(Stats.percentile(values, 0.95) == 95)
        #expect(Stats.percentile(values, 1) == 100)
        #expect(Stats.percentile([], 0.5) == 0)
    }

    /// A touch's time comes either from the clock since the device started or from the wall clock.
    @Test func ageOfATouch() {
        let now = Date()
        let fromStart = Date(timeIntervalSinceReferenceDate: 500)
        #expect(abs(Stats.age(of: fromStart, mediaNow: 500.02, wallNow: now) - 0.02) < 1e-9)
        let wall = now.addingTimeInterval(-0.03)
        #expect(abs(Stats.age(of: wall, mediaNow: 500, wallNow: now) - 0.03) < 1e-6)
    }
}
