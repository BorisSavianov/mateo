#if MATEO_TEST
import QuartzCore
#if os(macOS)
import AppKit
#endif

/// Calls back on every screen refresh.
@MainActor
final class DisplayTicks: NSObject {
    private var link: CADisplayLink?
    /// The last refresh's time, the time of the coming one and the time between them.
    private(set) var timestamp = 0.0, target = 0.0, period = 1.0 / 60
    var onTick: (() -> Void)?

    func start() {
        stop()
        #if os(macOS)
        link = NSScreen.main?.displayLink(target: self, selector: #selector(tick))
        #else
        link = CADisplayLink(target: self, selector: #selector(tick))
        #endif
        link?.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        timestamp = link.timestamp
        target = link.targetTimestamp
        if link.duration > 0 { period = link.duration }
        onTick?()
    }

    /// Waits for the coming refresh and gives the time it appears.
    func nextFrame() async -> Double {
        await withCheckedContinuation { continuation in
            onTick = { [unowned self] in
                onTick = nil
                continuation.resume(returning: target)
            }
        }
    }
}
#endif
