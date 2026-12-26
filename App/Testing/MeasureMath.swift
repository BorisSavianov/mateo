#if MATEO_TEST
import Foundation

/// Notes the screen refreshes that came late.
struct FrameLog {
    private var first: Double?, last = 0.0, late = 0.0
    private(set) var longestGap = 0.0

    /// Seconds of delay in each second watched.
    var latePerSecond: Double {
        guard let first, last > first else { return 0 }
        return late / (last - first)
    }

    mutating func tick(at time: Double, period: Double) {
        if first == nil {
            first = time
        } else {
            let gap = time - last
            longestGap = max(longestGap, gap)
            if gap > 1.5 * period { late += gap - period }
        }
        last = time
    }
}

enum Stats {
    /// The value that this share of all values does not exceed. 0 for none.
    static func percentile(_ values: [Double], _ fraction: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let rank = Int((fraction * Double(values.count)).rounded(.up)) - 1
        return values.sorted()[min(max(rank, 0), values.count - 1)]
    }

    /// How long ago a gesture's time was. It counts from the device's start on the iPhone, otherwise from the wall clock.
    static func age(of time: Date, mediaNow: Double, wallNow: Date) -> Double {
        let sinceStart = mediaNow - time.timeIntervalSinceReferenceDate
        return abs(sinceStart) < 60 ? sinceStart : wallNow.timeIntervalSince(time)
    }
}
#endif
