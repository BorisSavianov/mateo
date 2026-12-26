import ChessCore
import GameSession
import Observation
import SwiftUI

/// What both clocks show. Each side's reading changes only when its words do, so a running clock
/// redraws a few digits once a second and nothing else.
@MainActor
@Observable
final class GameClock {
    struct Reading: Equatable {
        /// `7:48`, or `19.9` in the last 20 seconds.
        var text: String
        var spoken: String
        /// What is left of the time at the start, from 0 to 1.
        var share: Double

        init(left: Int, of base: Int) {
            text = Self.text(left)
            spoken = Duration.seconds((left + 999) / 1000).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
            share = min(Double(left) / Double(base * 1000), 1)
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
    /// Told at each full second of the last ten, while that side's clock runs.
    @ObservationIgnored var onLastSeconds: (@MainActor (Side) -> Void)?
    @ObservationIgnored private var lastSecond: Int?
    @ObservationIgnored private var ticking: Task<Void, Never>?

    subscript(side: Side) -> Reading? { side == .white ? white : black }

    /// Milliseconds until the words for this much time change.
    nonisolated static func untilNext(_ left: Int) -> Int {
        left <= tenthsFrom ? left % 100 + 1 : (left - 1) % 1000 + 1
    }

    /// The second to count down, from 10 to 1. 11 stands for everything before, so that 10 is heard too.
    nonisolated static func lastSecond(_ left: Int?) -> Int? {
        guard let left, left > 0 else { return nil }
        return min((left + 999) / 1000, 11)
    }

    func follow(_ session: GameSession) {
        ticking?.cancel()
        lastSecond = nil // a second is only over while the clock runs
        read(session)
        guard session.state.deadline != nil else { return }
        ticking = Task { [weak self, weak session] in
            while !Task.isCancelled {
                guard let session, let clocks = session.clocks else { return }
                try? await Task.sleep(for: .milliseconds(Self.untilNext(clocks[session.state.game.position.sideToMove])), tolerance: .milliseconds(5))
                guard !Task.isCancelled else { return }
                self?.read(session)
            }
        }
    }

    func stop() { ticking?.cancel() }

    private func read(_ session: GameSession) {
        guard let clocks = session.clocks, let base = session.state.control?.base else { return }
        let next = (Reading(left: clocks.white, of: base), Reading(left: clocks.black, of: base))
        if white != next.0 { white = next.0 }
        if black != next.1 { black = next.1 }
        let side = session.state.game.position.sideToMove
        let second = Self.lastSecond(session.state.deadline == nil ? nil : clocks[side])
        if let second, let before = lastSecond, second < before { onLastSeconds?(side) }
        lastSecond = second
    }
}
