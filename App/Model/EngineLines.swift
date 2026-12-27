import ChessCore
import Foundation
import Observation
import Review

/// The engine's three best lines for the position on the board, on the analysis board and between key moments.
@MainActor
@Observable
final class EngineLines {
    /// Positions searched, and how many lines (A-036).
    static let nodes = 1_000_000, count = 3

    enum State: Equatable {
        case off, searching, failed
        case found([ScoredLine])
        /// Nobody can move.
        case over
    }

    typealias Ask = @Sendable (Position) async throws -> [ScoredLine]

    private(set) var state = State.off
    private(set) var position: Position?
    @ObservationIgnored private let ask: Ask
    @ObservationIgnored private let rest: Duration
    @ObservationIgnored private var search: Task<Void, Never>?

    /// `rest` is how long a position stays on the board before it's searched, so that stepping past asks for nothing.
    init(rest: Duration = .milliseconds(150), ask: @escaping Ask) {
        self.rest = rest
        self.ask = ask
    }

    var lines: [ScoredLine] {
        if case .found(let lines) = state { lines } else { [] }
    }

    /// Turns to another position, or stops with nil. The search before it ends.
    func follow(_ new: Position?) {
        guard new != position || state == .failed || (state == .off && new != nil) else { return }
        search?.cancel()
        position = new
        guard let new else { return state = .off }
        guard !new.legalMoves().isEmpty else { return state = .over }
        state = .searching
        search = Task { [ask, rest] in
            try? await Task.sleep(for: rest)
            guard !Task.isCancelled else { return }
            let lines = try? await ask(new)
            guard !Task.isCancelled else { return }
            state = lines.map { .found($0) } ?? .failed
        }
    }

    func settled() async { await search?.value }
}
