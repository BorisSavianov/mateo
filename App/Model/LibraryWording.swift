import ChessCore
import Foundation
import Storage

/// The words of Games, Recently Deleted and a saved game.
enum LibraryWording {
    static func moves(_ count: Int) -> String {
        count == 1 ? String(localized: "1 move") : String(localized: "\(count) moves")
    }

    /// `Won in 17 moves`, or `White won in 4 moves` when neither side is you.
    static func headline(_ game: LibraryGame) -> String {
        let count = moves((game.halfMoves + 1) / 2)
        guard let result = game.result else { return game.kind == .computer ? String(localized: "Unfinished, \(count)") : count }
        if result == .draw {
            return game.you == nil ? String(localized: "Draw in \(count)") : String(localized: "Drew in \(count)")
        }
        guard let you = game.you else {
            return result == .white ? String(localized: "White won in \(count)") : String(localized: "Black won in \(count)")
        }
        return (result == .white) == (you == .white) ? String(localized: "Won in \(count)") : String(localized: "Lost in \(count)")
    }

    static func name(_ text: String) -> String { text == "?" ? String(localized: "Unknown") : text }

    /// Who it was against, or both names.
    static func players(_ game: LibraryGame) -> String {
        if let label = game.label { return GameWording.strength(label) }
        if game.kind == .devices, let you = game.you {
            return (you == .white ? game.black : game.white) == "Mac"
                ? String(localized: "Someone on your Mac") : String(localized: "Someone on your iPhone")
        }
        if let you = game.you { return name(you == .white ? game.black : game.white) }
        return "\(name(game.white)) – \(name(game.black))"
    }

    static func detail(_ game: LibraryGame) -> String {
        var parts = [players(game)]
        if let opening = game.opening { parts.append(opening) }
        if game.of != nil { parts.append(String(localized: "Second version")) }
        return parts.joined(separator: ", ")
    }

    /// The day a game was played, as much of it as is known: `Today`, `December 21`, `November 2026`.
    static func day(_ begun: String?, today: Date = .now, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let parts = (begun ?? "").prefix(10).split(separator: "-").compactMap { Int($0) }
        guard let year = parts.first else { return String(localized: "No date") }
        if parts.count == 1 { return String(year) }
        guard let date = calendar.date(from: DateComponents(year: year, month: parts[1], day: parts.count > 2 ? parts[2] : 1, hour: 12))
        else { return String(localized: "No date") }
        if parts.count == 2 { return date.formatted(.dateTime.month(.wide).year().locale(locale)) }
        if calendar.isDate(date, inSameDayAs: today) { return String(localized: "Today") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        return calendar.component(.year, from: today) == year
            ? date.formatted(.dateTime.month(.wide).day().locale(locale)) : date.formatted(.dateTime.month(.wide).day().year().locale(locale))
    }

    /// `2026-11` as `November 2026`.
    static func month(_ period: String) -> String {
        period.count == 4 ? period : day(period)
    }

    static func daysLeft(_ days: Int) -> String {
        days == 1 ? String(localized: "1 day left") : String(localized: "\(days) days left")
    }

    // MARK: Importing

    static func added(_ summary: ImportSummary) -> String {
        if summary.found == 0 { return String(localized: "No games in this file") }
        if summary.added == 0 { return String(localized: "No games added") }
        if summary.added == summary.found {
            return summary.added == 1 ? String(localized: "1 game added") : String(localized: "\(summary.added) games added")
        }
        return String(localized: "\(summary.added) of \(summary.found) games added")
    }

    /// What happened to the games that weren't simply added, and what couldn't be read.
    static func notes(_ summary: ImportSummary) -> [String] {
        var notes: [String] = []
        if summary.stopped { notes.append(String(localized: "Stopped before the end of the file.")) }
        if summary.known > 0 {
            notes.append(summary.known == 1 ? String(localized: "1 was already in your games.")
                                            : String(localized: "\(summary.known) were already in your games."))
        }
        if summary.restored > 0 {
            notes.append(summary.restored == 1 ? String(localized: "1 came back from Recently Deleted.")
                                               : String(localized: "\(summary.restored) came back from Recently Deleted."))
        }
        if summary.longer > 0 {
            notes.append(summary.longer == 1 ? String(localized: "1 has more moves now.")
                                             : String(localized: "\(summary.longer) have more moves now."))
        }
        let problems = summary.problems.map(problem) + summary.tooLarge.map { String(localized: "Game \($0) is too large to keep.") }
        notes += problems.prefix(5)
        if problems.count > 5 { notes.append(String(localized: "And \(problems.count - 5) more couldn't be read.")) }
        return notes
    }

    private static func problem(_ problem: PGNProblem) -> String {
        let game = problem.game
        return switch problem.kind {
        case .illegalMove:
            if let move = problem.move { String(localized: "Game \(game) has an illegal move at move \(move).") }
            else { String(localized: "Game \(game) has an illegal move.") }
        case .unclosedComment, .unclosedVariation: String(localized: "Game \(game) breaks off in the middle.")
        case .noMoves: String(localized: "Game \(game) has no moves.")
        case .badStart: String(localized: "Game \(game) starts from an impossible position.")
        case .variant(let kind): String(localized: "Game \(game) is \(kind), another kind of chess.")
        case .tooLong, .tooManyMoves, .tooDeep: String(localized: "Game \(game) is too large to keep.")
        case .tooManyGames(let count): String(localized: "\(count) games after the first 20,000 weren't read.")
        case .unreadable, .badTag, .strayParenthesis: String(localized: "Game \(game) couldn't be read.")
        }
    }
}
