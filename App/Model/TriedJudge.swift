import ChessCore
import Foundation
import Observation
import Review

/// What your own move is, in a line beside a game: the position before it and the one after are searched.
@MainActor
@Observable
final class TriedJudge {
    struct Judged: Equatable {
        /// The position the move was made in.
        let before: Position
        let tried: TriedMove
    }

    private struct Asked: Equatable {
        let before: Position
        let move: Move
    }

    private(set) var judged: Judged?
    /// Told when a move has been judged.
    @ObservationIgnored var onJudged: (() -> Void)?
    @ObservationIgnored private let check: BetterMove.Check
    @ObservationIgnored private var asked: Asked?
    @ObservationIgnored private var search: Task<Void, Never>?

    init(check: @escaping BetterMove.Check) { self.check = check }

    /// Turns to another move, or stops with nil. `played` is the game's move from the same position, and the mover's
    /// winning chance once it was made.
    func follow(_ before: Position?, _ move: Move?, played: (move: Move, chance: Double)? = nil) {
        let new = before.flatMap { before in move.map { Asked(before: before, move: $0) } }
        guard new != asked else { return }
        asked = new
        search?.cancel()
        judged = nil
        guard let new, new.before.legalMoves().contains(new.move) else { return }
        search = Task { [check] in
            let after = new.before.applying(new.move)
            guard let best = try? await check(new.before), !Task.isCancelled else { return }
            var line: ScoredLine?
            if !after.legalMoves().isEmpty {
                line = try? await check(after)
                guard line != nil, !Task.isCancelled else { return }
            }
            judged = Judged(before: new.before, tried: TriedMove(new.before, new.move, best: best, after: line, played: played))
            onJudged?()
        }
    }

    func settled() async { await search?.value }
}
