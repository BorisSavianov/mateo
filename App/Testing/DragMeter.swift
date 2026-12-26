#if MATEO_TEST
import BoardUI
import Observation
import QuartzCore

/// How long after your finger moves the piece can be seen to have moved.
@MainActor
@Observable
final class DragMeter: TouchMeter {
    static let wanted = 1000
    /// Updated every 50 samples, so that showing it does not slow what is measured.
    private(set) var shownCount = 0
    private(set) var results: Results?
    @ObservationIgnored private var samples: [Double] = []
    @ObservationIgnored private let ticks = DisplayTicks()

    struct Results {
        let median, ninetyFifth, longest: Double
        let over100: Int
    }

    func start() {
        samples = []
        shownCount = 0
        results = nil
        ticks.start()
    }

    func stop() { ticks.stop() }

    func dragged(touchedAt time: Date) {
        guard results == nil else { return }
        let now = CACurrentMediaTime()
        // The age of the touch here, then the wait for the coming refresh and one refresh to show it.
        samples.append(Stats.age(of: time, mediaNow: now, wallNow: Date()) + max(0, ticks.target - now) + ticks.period)
        if samples.count % 50 == 0 { shownCount = samples.count }
        if samples.count == Self.wanted {
            let ms = samples.map { $0 * 1000 }
            results = Results(median: Stats.percentile(ms, 0.5), ninetyFifth: Stats.percentile(ms, 0.95),
                              longest: ms.max() ?? 0, over100: ms.filter { $0 > 100 }.count)
            ticks.stop()
        }
    }
}
#endif
