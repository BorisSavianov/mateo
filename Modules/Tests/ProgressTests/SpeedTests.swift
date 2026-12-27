import Engines
import Foundation
import GRDB
@testable import Storage
import Testing
import Training

/// The limit of the performance strategy for statistics, on the history it was measured with in Phase 6: 20,000 games
/// and 60,000 attempts at puzzles, from a collection of 150,000.
@Suite(.serialized) struct SpeedTests {
    private static let games = 20_000, days = 5_000, attemptsADay = 12
    private static let patterns = ["fork", "pin", "skewer", "backRankMate", "discoveredAttack", "hangingPiece", "deflection"]

    /// All games are against the computer and count, which is the most work. Their lines in the list are written
    /// directly, because rebuilding that many from the records takes minutes (docs/plans/chess-milestone-10.md).
    private static func fill(_ store: TestDatabase) async throws {
        try await store.database.pool.write { db in
            let start = 1_300_000_000_000, day = 86_400_000
            for number in 0..<games {
                try db.execute(sql: """
                    insert into library (id, kind, ended, finished, result, you, setting, style, label, counted, moves) values (?, 0, ?, 1, ?, 0, ?, ?, 1000, 1, 40)
                    """, arguments: ["\(number)", Double(start + number * day / 4) / 1000, [0, 1, 0, 1, 2][number % 5], 800 + number % 600, Style.allCases[number % 4].rawValue])
            }
            for number in 0..<days {
                let date = LocalDay("2011-03-13")!.adding(number).description
                let entries = (0..<attemptsADay).map { index in
                    let id = number * attemptsADay + index
                    return """
                        "\(id)":[{"t":"try","p":"p\(id)","r":\(900 + id % 300),"rd":80,"ok":\(id % 3 != 0),"wrong":null,"ms":31000,"how":"session"},[\(start + number * day + index * 60_000),"k7q2m4xa"]]
                        """
                }
                let body = #"{"v":1,"device":"k7q2m4xa","day":"\#(date)","e":{\#(entries.joined(separator: ","))}}"#
                try db.execute(sql: "insert into record (name, kind, body, unsent, edit) values (?, 2, ?, 0, 1)", arguments: ["day-k7q2m4xa-\(number)", Data(body.utf8)])
            }
        }
    }

    /// The tables of the app's own file that hold the patterns, two for each puzzle.
    private static func collection(in folder: URL) throws -> PuzzlePatterns {
        let url = folder.appending(path: "Collection.sqlite")
        try DatabaseQueue(path: url.path).write { db in
            try db.execute(sql: """
                create table theme (id integer primary key, name text not null unique, pattern integer not null);
                create table puzzle_theme (puzzle text not null, theme integer not null, primary key (puzzle, theme)) without rowid;
                """)
            for (index, name) in patterns.enumerated() { try db.execute(sql: "insert into theme values (?, ?, 1)", arguments: [index, name]) }
            for number in 0..<150_000 {
                for theme in Set([number % 7, number % 5]) { try db.execute(sql: "insert into puzzle_theme values (?, ?)", arguments: ["p\(number)", theme]) }
            }
        }
        return try PuzzlePatterns(contentsOf: url)
    }

    /// The processor's time for work on this thread, so that whatever else is running doesn't count.
    private static func seconds(_ body: () throws -> Void) rethrows -> Double {
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        try body()
        return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
    }

    @Test func statisticsAreReadyInTime() async throws {
        let store = try await TestDatabase()
        try await Self.fill(store)
        try Self.measure(store.database.pool, Self.collection(in: store.folder))
    }

    /// Without `async`, so that all of it stays on one thread.
    private static func measure(_ pool: any DatabaseWriter, _ collection: PuzzlePatterns) throws {
        let listing = try seconds { try pool.write { try GameDatabase.rebuildDays($0) } }
        var whole: [Double] = [], reading: [Double] = [], themes: [Double] = []
        for _ in 0..<7 {
            var rows: ProgressRows?, patterns: [String: Set<String>] = [:], figures: ProgressFigures?
            reading.append(try seconds { rows = try pool.read { try GameDatabase.progressRows($0) } })
            themes.append(try seconds { patterns = try collection.patterns(of: rows!.attempts.map(\.puzzle)) })
            whole.append(reading.last! + themes.last! + seconds { figures = ProgressFigures(rows!, patterns: patterns) })
            #expect(figures!.practised.count == days && figures!.strength.games == games && figures!.themes.count == 7)
        }
        func shown(_ times: [Double]) -> String { "first \(Int(times[0] * 1000)) ms, middle \(Int(times.sorted()[3] * 1000)), worst \(Int(times.max()! * 1000))" }
        print("statistics: \(shown(whole)); of it reading: \(shown(reading)); patterns: \(shown(themes)); listing all day records again: \(Int(listing * 1000)) ms")
        #if !DEBUG
        // `taskpolicy -b` keeps a process on the slow cores, where the same queries took 2.5 times the processor's
        // time. The limit is for the app, which isn't held back, so only an ordinary run can prove it.
        let throttled = getpriority(PRIO_DARWIN_PROCESS, 0) != 0
        if throttled { print("statistics: held back by taskpolicy, so the limit of 300 ms wasn't tested") }
        #expect(whole.sorted()[3] <= (throttled ? 0.75 : 0.3))
        #endif
    }
}
