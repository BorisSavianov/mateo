import ChessCore
import Foundation
import Review
import Storage

/// The mistakes you repeat, worked out from your stored reviews each time Progress opens. Nothing is saved.
struct HabitList: Sendable {
    struct Listed: Sendable, Hashable {
        /// `14.Bb2 was a mistake`.
        let title: String
        /// Who the game was against, and when.
        let detail: String
    }

    let habits: Habits
    let listed: [Habits.Moment: Listed]

    @concurrent static func read(_ database: GameDatabase, names: OpeningNames?) async throws -> HabitList {
        var slips: [(moment: Habits.Moment, reason: Reason?)] = [], listed: [Habits.Moment: Listed] = [:], games = 0
        for (record, side) in try await database.reviewedGames() {
            try Task.checkCancellation()
            // Only a review that got to its end: half of one would leave half the game looking careful.
            let line = ReviewedLine(record)
            guard let kept = record.reviewToGoOnWith else { continue }
            let figures = ReviewFigures(kept, of: line)
            guard figures.isComplete(moves: line.moves.count) else { continue }
            let input = figures.input(start: line.start, moves: line.moves)
            guard let review = try? GameReview(input, inOpeningList: { names?.contains($0) == true }) else { continue }
            games += 1
            let reasons = review.reasons(for: input), game = try await database.libraryGame(record.id)
            let detail = game.map { "\(LibraryWording.players($0)), \(LibraryWording.day($0.begun))" } ?? ""
            for (index, move) in review.moves.enumerated() where line.positions[index].sideToMove == side {
                switch move.label {
                case .inaccuracy, .mistake, .blunder, .missedWin:
                    let moment = Habits.Moment(game: record.id, halfMove: index + 1), before = line.positions[index]
                    slips.append((moment, reasons[index + 1]))
                    listed[moment] = Listed(title: ReviewWording.title(before.san(for: line.moves[index]), move.label, before: before),
                                            detail: detail)
                case .brilliant, .strong, .best, .opening, nil: continue
                }
            }
        }
        return HabitList(habits: Habits(slips, games: games), listed: listed)
    }
}

/// What a habit is called, and what to look at before you move.
enum HabitWording {
    static func name(_ habit: Habit) -> String {
        switch habit {
        case .loses(let pattern?): String(localized: "Lost material: \(phrase(pattern))")
        case .loses(nil): String(localized: "Lost material")
        case .misses(let pattern?): String(localized: "Missed: \(phrase(pattern))")
        case .misses(nil): String(localized: "Missed a chance to win material")
        case .allowsMate: String(localized: "Allowed a mate")
        case .missesMate: String(localized: "Missed a mate")
        }
    }

    static func advice(_ habit: Habit) -> String {
        switch habit {
        case .loses(let pattern?): warning(pattern)
        case .loses(nil): String(localized: "Before you move, look at every capture your opponent gets.")
        case .misses(let pattern?): String(localized: "Before you move, look for \(phrase(pattern)).")
        case .misses(nil): String(localized: "Before you move, look at every capture you have.")
        case .allowsMate: String(localized: "Before you move, look at every check your opponent would have.")
        case .missesMate: String(localized: "Before you move, look at every check you have.")
        }
    }

    private static func phrase(_ pattern: Reason.Pattern) -> String {
        switch pattern {
        case .promotion: String(localized: "a pawn that gets through")
        case .leftUnprotected: String(localized: "an unprotected piece")
        case .cheaperPiece: String(localized: "a cheaper piece taking a dearer one")
        case .attackedMore: String(localized: "a piece attacked more than it's protected")
        case .pinnedProtector: String(localized: "a protector that can't move")
        case .doubleCheck: String(localized: "a double check")
        case .fork: String(localized: "a fork")
        case .discoveredCheck: String(localized: "a discovered check")
        case .discoveredAttack: String(localized: "a discovered attack")
        case .skewer: String(localized: "a skewer")
        case .protectorRemoved: String(localized: "a protector taken away")
        case .pin: String(localized: "a pin")
        case .trappedPiece: String(localized: "a trapped piece")
        case .checkWinsTime: String(localized: "a check that wins time")
        case .twoThreats: String(localized: "two threats at once")
        }
    }

    private static func warning(_ pattern: Reason.Pattern) -> String {
        switch pattern {
        case .promotion: String(localized: "Count how soon each passed pawn can get through.")
        case .leftUnprotected: String(localized: "Check that every piece you leave behind is protected.")
        case .cheaperPiece: String(localized: "Check whether a pawn or a smaller piece can take the piece you move.")
        case .attackedMore: String(localized: "Count the attackers and protectors of the square you move to.")
        case .pinnedProtector: String(localized: "Check that your protectors are free to take back.")
        case .doubleCheck: String(localized: "Watch for two pieces that can check at once.")
        case .fork: String(localized: "Look for a square from which one of their pieces would attack two of yours.")
        case .discoveredCheck: String(localized: "Watch what stands behind a piece that can move with check.")
        case .discoveredAttack: String(localized: "Watch what a moving piece would uncover behind it.")
        case .skewer: String(localized: "Watch for two of your pieces in line, the dearer one in front.")
        case .protectorRemoved: String(localized: "Ask what happens if your protector is taken or driven away.")
        case .pin: String(localized: "Watch for pieces in line with your king or queen.")
        case .trappedPiece: String(localized: "Before a piece goes deep, check that it has a way back.")
        case .checkWinsTime: String(localized: "Look at every check your opponent has after your move.")
        case .twoThreats: String(localized: "Ask what your opponent's last move threatens, and then what else.")
        }
    }
}
