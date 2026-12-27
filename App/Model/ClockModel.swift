import BoardUI
import GameSession
import Observation
import Storage
import SwiftUI

/// The chess clock on screen. Each half redraws only when its words change.
@MainActor
@Observable
final class ClockModel {
    private(set) var clock: ChessClock
    private(set) var near: GameClock.Reading
    private(set) var far: GameClock.Reading

    @ObservationIgnored private let timer: any GameTimer
    @ObservationIgnored private var ticking: Task<Void, Never>?
    @ObservationIgnored private var lastSecond: Int?
    /// Told after every press, pause, end and new start, to keep the times.
    @ObservationIgnored var onChange: (@MainActor () -> Void)?
    @ObservationIgnored var hear: (@MainActor ([BoardSound]) -> Void)?

    init(_ clock: ChessClock = ChessClock(control: .preselected), timer: any GameTimer = SystemTimer()) {
        self.clock = clock
        self.timer = timer
        let now = timer.now
        near = GameClock.Reading(left: clock.milliseconds(.near, at: now), of: clock.control.base)
        far = GameClock.Reading(left: clock.milliseconds(.far, at: now), of: clock.control.base)
    }

    func reading(_ player: ChessClock.Player) -> GameClock.Reading { player == .near ? near : far }

    func press(_ player: ChessClock.Player) {
        if clock.press(player, at: timer.now) { hear?([.setDown]) }
        changed()
    }

    func pause() {
        clock.pause(at: timer.now)
        changed()
    }

    /// Both sides get the full time again, the present one or another.
    func reset(_ control: TimeControl? = nil) {
        clock = ChessClock(control: control ?? clock.control)
        changed()
    }

    private func changed() {
        lastSecond = nil
        look()
        onChange?()
        ticking?.cancel()
        guard clock.deadline != nil else { return }
        ticking = Task { [weak self, timer] in
            while !Task.isCancelled {
                guard let self, case .running(let player) = clock.phase else { return }
                let now = timer.now, wait = GameClock.untilNext(clock.milliseconds(player, at: now))
                try? await timer.sleep(until: now + .milliseconds(wait))
                guard !Task.isCancelled else { return }
                if clock.expire(at: timer.now) {
                    look()
                    hear?([.gameOver])
                    onChange?()
                    return
                }
                look()
            }
        }
    }

    private func look() {
        let now = timer.now, base = clock.control.base
        let next = (GameClock.Reading(left: clock.milliseconds(.near, at: now), of: base),
                    GameClock.Reading(left: clock.milliseconds(.far, at: now), of: base))
        if near != next.0 { near = next.0 }
        if far != next.1 { far = next.1 }
        guard case .running(let player) = clock.phase else { return lastSecond = nil }
        let second = GameClock.lastSecond(clock.milliseconds(player, at: now))
        if let second, let before = lastSecond, second < before { hear?([.tick]) }
        lastSecond = second
    }

    // MARK: Keeping it

    /// `{"clock": "600+0", "left": [600000, 598200], "moves": [3, 2], "turn": 1}` in this device's own settings.
    var json: JSON {
        let now = timer.now
        return .object(["clock": .string(clock.control.notation), "turn": clock.turn.map { .int($0.rawValue) } ?? .null,
                        "left": .array(ChessClock.Player.allCases.map { .int(clock.milliseconds($0, at: now)) }),
                        "moves": .array(clock.moves.map(JSON.int))])
    }

    static func clock(_ json: JSON?) -> ChessClock? {
        guard let json, let control = json["clock"]?.string.flatMap({ TimeControl($0) }) else { return nil }
        let left = json["left"]?.array?.compactMap(\.int) ?? [], moves = json["moves"]?.array?.compactMap(\.int) ?? []
        return ChessClock(control: control, left: left, moves: moves, turn: json["turn"]?.int.flatMap(ChessClock.Player.init)) ?? ChessClock(control: control)
    }
}
