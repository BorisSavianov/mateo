import ChessCore
import GameSession
import Observation
import SwiftUI

/// A game whose clocks can be shown: against the computer, or against your other device.
@MainActor
protocol ClockSource: AnyObject {
    var clocks: Clocks? { get }
    /// Seconds at the start, or nil without a clock.
    var clockBase: Int? { get }
    /// Whose clock runs just now.
    var runningSide: Side? { get }
}

extension GameSession: ClockSource {
    var clockBase: Int? { state.control?.base }
    var runningSide: Side? { state.deadline == nil ? nil : state.game.position.sideToMove }
}

extension LinkedSession: ClockSource {
    var clockBase: Int? { state?.control?.base }
    var runningSide: Side? { isClockRunning ? state?.game.position.sideToMove : nil }
}

/// What both clocks show. Each side's reading changes only when its words do, so a running clock
/// redraws a few digits and nothing else.
@MainActor
@Observable
final class GameClock {
    struct Reading: Equatable {
        /// `7:48`, or `19.9` in the last 20 seconds.
        var text: String
        /// The same with zeros: no time with as many digits is wider. The clock keeps this much room, so that a new
        /// digit doesn't lay out everything around it again.
        var room: String
        var spoken: String { Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)) }
        /// What is left of the time at the start, from 0 to 1, in whole seconds.
        var share: Double
        private var seconds: Int

        init(left: Int, of base: Int) {
            text = Self.text(left)
            room = String(text.map { $0.isNumber ? "0" : $0 })
            seconds = (left + 999) / 1000
            share = min(Double(seconds) / Double(base), 1)
        }

        /// Everything but the digits, which changes once a second also while tenths run.
        var withoutDigits: Reading {
            var rest = self
            rest.text = ""
            return rest
        }

        static func text(_ left: Int) -> String {
            if left <= GameClock.tenthsFrom { return "\(left / 1000).\(left % 1000 / 100)" }
            // A second is counted until it's over, so ten minutes begin as 10:00.
            let seconds = (left + 999) / 1000
            let tail = String(format: "%02d", seconds % 60)
            return seconds < 3600 ? "\(seconds / 60):\(tail)" : "\(seconds / 3600):" + String(format: "%02d", seconds / 60 % 60) + ":\(tail)"
        }
    }

    nonisolated static let tenthsFrom = 20_000

    private(set) var white: Reading?
    private(set) var black: Reading?
    /// The same without the digits, for whatever needn't be drawn ten times a second.
    private(set) var whiteFrame: Reading?
    private(set) var blackFrame: Reading?
    /// Told at each full second of the last ten, while that side's clock runs.
    @ObservationIgnored var onLastSeconds: (@MainActor (Side) -> Void)?
    @ObservationIgnored private var lastSecond: Int?
    @ObservationIgnored private var ticking: Task<Void, Never>?

    subscript(side: Side) -> Reading? { side == .white ? white : black }
    func frame(_ side: Side) -> Reading? { side == .white ? whiteFrame : blackFrame }

    /// Milliseconds until the words for this much time change.
    nonisolated static func untilNext(_ left: Int) -> Int {
        left <= tenthsFrom ? left % 100 + 1 : (left - 1) % 1000 + 1
    }

    /// The second to count down, from 10 to 1. 11 stands for everything before, so that 10 is heard too.
    nonisolated static func lastSecond(_ left: Int?) -> Int? {
        guard let left, left > 0 else { return nil }
        return min((left + 999) / 1000, 11)
    }

    func follow(_ session: any ClockSource) {
        ticking?.cancel()
        lastSecond = nil // a second is only over while the clock runs
        read(session)
        guard session.runningSide != nil else { return }
        ticking = Task { [weak self, weak session] in
            while !Task.isCancelled {
                guard let session, let clocks = session.clocks, let side = session.runningSide else { return }
                try? await Task.sleep(for: .milliseconds(Self.untilNext(clocks[side])), tolerance: .milliseconds(5))
                guard !Task.isCancelled else { return }
                self?.read(session)
            }
        }
    }

    func stop() { ticking?.cancel() }

    private func read(_ session: any ClockSource) {
        guard let clocks = session.clocks, let base = session.clockBase else {
            if white != nil { white = nil }
            if black != nil { black = nil }
            if whiteFrame != nil { whiteFrame = nil }
            if blackFrame != nil { blackFrame = nil }
            return
        }
        let next = (Reading(left: clocks.white, of: base), Reading(left: clocks.black, of: base))
        if white != next.0 { white = next.0 }
        if black != next.1 { black = next.1 }
        let frames = (next.0.withoutDigits, next.1.withoutDigits)
        if whiteFrame != frames.0 { whiteFrame = frames.0 }
        if blackFrame != frames.1 { blackFrame = frames.1 }
        let side = session.runningSide
        let second = Self.lastSecond(side.map { clocks[$0] })
        if let side, let second, let before = lastSecond, second < before { onLastSeconds?(side) }
        lastSecond = second
    }
}
