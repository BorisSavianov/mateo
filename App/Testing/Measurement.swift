#if MATEO_TEST
import BoardUI
import ChessCore
import Darwin
import SwiftUI

/// The fixed measurement, started with the argument -measure. It prints one line per number and quits.
@MainActor
struct Measurement {
    let model: BoardModel
    let side: CGFloat
    private let ticks = DisplayTicks()

    static var wanted: Bool { ProcessInfo.processInfo.arguments.contains("-measure") }
    /// Only the start time, for repeated launches.
    private static var startOnly: Bool { ProcessInfo.processInfo.arguments.contains("-start-only") }
    /// Only the sliding pieces, while working on their cost.
    private static var slideOnly: Bool { ProcessInfo.processInfo.arguments.contains("-slide-only") }

    func run() async {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
        ticks.start()
        _ = await ticks.nextFrame()
        print("M|start ms|\(Self.number((Self.wallNow - Self.processStart) * 1000))")
        ticks.stop()
        if Self.startOnly { finish() }

        if !Self.slideOnly { await still() }

        await watch("sliding") {
            var random = SplitMix64(seed: 1)
            for _ in 0..<100 {
                if model.board.game.outcome != nil { model.board.restart() }
                guard let move = model.board.game.position.legalMoves().randomElement(using: &random) else { continue }
                model.board.activate(move.from)
                model.board.activate(move.to)
                if model.board.promotion != nil { model.board.choose(.queen) }
                try? await Task.sleep(for: .seconds(0.3))
            }
        }

        if Self.slideOnly { finish() }

        model.board.restart()
        await watch("dragging") {
            let start = CGPoint(x: side * 4.5 / 8, y: side * 6.5 / 8)
            model.board.touchBegan(on: Square("e2"), at: start)
            for step in 0..<1200 {
                let t = Double(step) / 60
                let point = CGPoint(x: side * (0.5 + 0.42 * sin(t * 2.1)), y: side * (0.5 + 0.42 * cos(t * 1.3)))
                let file = min(7, max(0, Int(point.x / side * 8))), row = min(7, max(0, Int(point.y / side * 8)))
                model.board.touchMoved(to: point, over: Square(file: file, rank: 7 - row))
                _ = await ticks.nextFrame()
            }
            model.board.cancelTouch()
        }

        ticks.start()
        var reactions: [Double] = []
        for _ in 0..<100 {
            _ = await ticks.nextFrame()
            let pressed = CACurrentMediaTime()
            model.board.turn()
            let shown = await ticks.nextFrame()
            reactions.append((shown - pressed) * 1000)
            try? await Task.sleep(for: .seconds(0.4))
        }
        ticks.stop()
        print("M|button to screen, median ms|\(Self.number(Stats.percentile(reactions, 0.5)))")
        print("M|button to screen, longest ms|\(Self.number(reactions.max() ?? 0))")
        print("M|memory after all of it MB|\(Self.number(Self.memory))")
        finish()
    }

    /// Memory and processor use with nothing happening.
    private func still() async {
        try? await Task.sleep(for: .seconds(3))
        print("M|memory, first screen MB|\(Self.number(Self.memory))")
        // Second by second, to tell a steady cost from one burst.
        var seconds: [Double] = []
        for _ in 0..<10 {
            let before = Self.processor
            try? await Task.sleep(for: .seconds(1))
            seconds.append((Self.processor - before) * 100)
        }
        print("M|processor, board still %|\(Self.number(seconds.reduce(0, +) / 10))")
        print("M|processor, board still, busiest second %|\(Self.number(seconds.max() ?? 0))")
    }

    /// Frames and processor use while something moves.
    private func watch(_ what: String, _ move: () async -> Void) async {
        try? await Task.sleep(for: .seconds(1))
        var log = FrameLog()
        let watcher = DisplayTicks()
        watcher.onTick = { log.tick(at: watcher.timestamp, period: watcher.period) }
        ticks.start()
        watcher.start()
        let processor = Self.processor, began = CACurrentMediaTime()
        await move()
        let used = (Self.processor - processor) / (CACurrentMediaTime() - began)
        watcher.stop()
        ticks.stop()
        print("M|\(what), late ms per second|\(Self.number(log.latePerSecond * 1000))")
        print("M|\(what), longest pause ms|\(Self.number(log.longestGap * 1000))")
        print("M|\(what), processor %|\(Self.number(used * 100))")
    }

    private func finish() -> Never {
        print("M|done|")
        fflush(stdout)
        exit(0)
    }

    private static func number(_ value: Double) -> String { String(format: "%.1f", value) }

    private static var wallNow: Double {
        var time = timeval()
        gettimeofday(&time, nil)
        return Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000
    }

    private static var processStart: Double {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&name, 4, &info, &size, nil, 0)
        let time = info.kp_proc.p_un.__p_starttime
        return Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000
    }

    /// Seconds of processor time used so far.
    private static var processor: Double {
        var use = rusage()
        getrusage(RUSAGE_SELF, &use)
        let user = use.ru_utime, system = use.ru_stime
        return Double(user.tv_sec + system.tv_sec) + Double(user.tv_usec + system.tv_usec) / 1_000_000
    }

    /// The memory the system counts against the app.
    static var memory: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}

extension View {
    /// Runs the measurement over this screen when the test version is asked to.
    func measuredIfAsked(_ model: BoardModel) -> some View {
        modifier(Measured(model: model))
    }
}

private struct Measured: ViewModifier {
    let model: BoardModel
    @State private var side: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { min($0.size.width, $0.size.height) } action: { side = $0 }
            .task {
                if Measurement.wanted { await Measurement(model: model, side: side).run() }
                if EngineMemory.wanted { await EngineMemory.run() }
                #if os(macOS)
                if Snapshot.wanted { await Snapshot.take() }
                #endif
            }
    }
}
#endif
