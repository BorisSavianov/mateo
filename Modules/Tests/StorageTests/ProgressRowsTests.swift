import ChessCore
import Foundation
import GRDB
@testable import Storage
import Testing

/// Puts a record into the database as if it had arrived, without the lists worked out from it.
func put(_ name: String, kind: Int, _ body: String, in database: GameDatabase) async throws {
    try await database.pool.write { db in
        try db.execute(sql: "insert or replace into record (name, kind, body, unsent, edit) values (?, ?, ?, 0, 1)",
                       arguments: [name, kind, Data(body.utf8)])
    }
}

@Suite struct ProgressRowsTests {
    let folder = Folder(), clock = FakeClock()

    func open() async throws -> GameDatabase { try await GameDatabase.open(in: folder.url, keptDeviceID: nil, clock: clock.now) }

    /// The example in section 19 of the data reference.
    static let exampleDay = #"""
    {"v": 1, "device": "k7q2m4xa", "day": "2027-01-05", "e": {
        "ca978112ca1b": [{"t": "start", "r": 1000}, [1799161930000, "k7q2m4xa"]],
        "3e23e8160039": [{"t": "try", "p": "0aBcD", "r": 1104, "rd": 77, "ok": false, "wrong": "g5f7", "ms": 31000, "how": "session"}, [1799162030000, "k7q2m4xa"]],
        "2e7d2c03a950": [{"t": "rating", "site": "chess.com", "pool": "rapid", "r": 1050}, [1799162930000, "k7q2m4xa"]]
    }}
    """#

    private func rows(day body: String) async throws -> ProgressRows {
        let database = try await open()
        try await put("day-k7q2m4xa-20270105", kind: 2, body, in: database)
        try await database.pool.write { try GameDatabase.rebuildLists($0) }
        return try await database.progressRows()
    }

    private func day(_ entries: String) -> String { #"{"v": 1, "device": "k7q2m4xa", "day": "2027-01-05", "e": {\#(entries)}}"# }

    // MARK: Day records

    @Test func readsTheExampleDay() async throws {
        let rows = try await rows(day: Self.exampleDay)
        #expect(rows.attempts == [AttemptRow(puzzle: "0aBcD", rating: 1104, deviation: 77, solved: false, wrong: "g5f7", milliseconds: 31000,
                                            how: "session", day: "2027-01-05", stamp: Stamp(milliseconds: 1_799_162_030_000, device: "k7q2m4xa"))])
        #expect(rows.starts == [RatingRow(rating: 1000, stamp: Stamp(milliseconds: 1_799_161_930_000, device: "k7q2m4xa"))])
        #expect(rows.entered == [RatingRow(rating: 1050, stamp: Stamp(milliseconds: 1_799_162_930_000, device: "k7q2m4xa"))])
    }

    @Test func aPuzzleFromYourOwnGameHasNoRating() async throws {
        let rows = try await rows(day: day(#""a": [{"t": "try", "p": "50d8:41", "r": null, "rd": null, "ok": true, "wrong": null, "ms": 5, "how": "own"}, [7, "b"]]"#))
        #expect(rows.attempts.map(\.puzzle) == ["50d8:41"] && rows.attempts[0].rating == nil && rows.attempts[0].wrong == nil)
    }

    @Test func aClearedRatingIsKeptAndOtherSitesAreNot() async throws {
        let rows = try await rows(day: day("""
            "a": [{"t": "rating", "site": "chess.com", "pool": "rapid", "r": null}, [7, "b"]],
            "b": [{"t": "rating", "site": "chess.com", "pool": "blitz", "r": 900}, [8, "b"]],
            "c": [{"t": "rating", "site": "lichess.org", "pool": "rapid", "r": 1500}, [9, "b"]]
            """))
        #expect(rows.entered == [RatingRow(rating: nil, stamp: Stamp(milliseconds: 7, device: "b"))])
    }

    /// Whatever can't be used is left out, and the entries beside it still count.
    @Test func damagedEntriesAreLeftOut() async throws {
        let good = #"[{"t": "try", "p": "good", "r": 1100, "rd": 80, "ok": true, "wrong": null, "ms": 5, "how": "daily"}, [7, "b"]]"#
        let rows = try await rows(day: day("""
            "good": \(good), "1": null, "2": [], "3": [{"t": "try"}, [7, "b"]], "4": [{"t": "later kind", "x": 1}, [7, "b"]],
            "5": [{"t": "try", "p": "no stamp", "r": 1100, "rd": 80, "ok": true, "ms": 5, "how": "daily"}],
            "6": [{"t": "try", "p": "no answer", "r": 1100, "rd": 80, "ms": 5, "how": "daily"}, [7, "b"]],
            "7": [{"t": "try", "p": "unknown kind", "r": 1100, "rd": 80, "ok": true, "ms": 5, "how": "blindfold"}, [7, "b"]],
            "8": [{"t": "try", "p": "", "r": 1100, "rd": 80, "ok": true, "ms": 5, "how": "daily"}, [7, "b"]],
            "9": [{"t": "try", "p": "before time", "r": 1100, "rd": 80, "ok": true, "ms": 5, "how": "daily"}, [-7, "b"]],
            "10": [{"t": "try", "p": "after time", "r": 1100, "rd": 80, "ok": true, "ms": 5, "how": "daily"}, [9223372036854775807, "b"]],
            "11": [{"t": "start", "r": "high"}, [7, "b"]], "12": "text", "13": [{"t": "try", "p": 5, "ok": true, "how": "daily"}, [7, "b"]]
            """))
        #expect(rows.attempts.map(\.puzzle) == ["good"] && rows.starts.isEmpty && rows.entered.isEmpty)
    }

    /// An impossible rating makes the attempt unrated, but the day still counts as practice.
    @Test(arguments: ["-1, \"rd\": 80", "99999, \"rd\": 80", "1100, \"rd\": -3", "1100, \"rd\": 5000", "\"1100\", \"rd\": 80", "1100"])
    func anImpossiblePuzzleRatingIsDropped(rating: String) async throws {
        let rows = try await rows(day: day(#""a": [{"t": "try", "p": "a", "r": \#(rating), "ok": true, "how": "daily"}, [7, "b"]]"#))
        #expect(rows.attempts.count == 1 && (rows.attempts[0].rating == nil || rows.attempts[0].deviation == nil))
    }

    @Test(arguments: ["", "{", "[]", "{}", #"{"v": 1, "e": []}"#, #"{"v": 1, "e": {"a": [{"t": "start", "r": 1000}, [7, "b"]]}}"#])
    func aDayRecordThatCannotBeReadIsPassedOver(body: String) async throws {
        let rows = try await rows(day: body)
        #expect(rows.attempts.isEmpty && rows.starts.isEmpty)
    }

    @Test func listingADayAgainAddsOnlyWhatIsNew() async throws {
        let database = try await open()
        func list(_ body: String) async throws {
            try await database.pool.write { try GameDatabase.listDay(JSON(Data(body.utf8)), $0) }
        }
        let one = #""a": [{"t": "try", "p": "one", "r": 1100, "rd": 80, "ok": true, "wrong": null, "ms": 5, "how": "daily"}, [7, "b"]]"#
        let two = #""b": [{"t": "try", "p": "two", "r": 1100, "rd": 80, "ok": true, "wrong": null, "ms": 5, "how": "daily"}, [6, "b"]]"#
        try await list(day(one))
        try await list(day(one + "," + two))
        #expect(try await database.progressRows().attempts.map(\.puzzle) == ["two", "one"])
    }

    // MARK: Counted games

    @Test func countedGamesAreFinishedOnesFromYourSide() async throws {
        let database = try await open()
        func save(_ id: String, _ log: String, human: Side = .white, aids: [Int] = [], start: String? = nil, computer: ComputerPlayer? = nil) async throws {
            let record = GameRecord.againstComputer(id: id, begun: Date(timeIntervalSince1970: 0), start: start, clock: nil, human: human,
                                                    computer: computer ?? ComputerPlayer(setting: 1067, label: 1000, style: "tricky"))
            clock.set(clock.time.withLock { $0 }.timeIntervalSince1970 + 10)
            try await database.savePlay(of: record, log: log, left: [], now: nil, aids: aids)
        }
        try await save("won", "e2e4 e7e5 1-0:resignation")
        try await save("lost", "e2e4 e7e5 1-0:resignation", human: .black)
        try await save("drawn", "e2e4 e7e5 1/2-1/2:agreement")
        try await save("going on", "e2e4 e7e5")
        try await save("took back", "e2e4 e7e5 <2 d2d4 1-0:resignation")
        try await save("hint", "e2e4 e7e5 1-0:resignation", aids: [1])
        try await save("own start", "e2e4 1-0:resignation", start: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
        try await save("stockfish", "e2e4 e7e5 0-1:resignation", computer: .stockfish)
        try await save("deleted", "e2e4 e7e5 1-0:resignation")
        try await database.setDeleted("deleted", true)

        let games = try await database.progressRows().games
        #expect(games.map(\.id) == ["won", "lost", "drawn"] && games.map(\.score) == [1, 0, 0.5])
        #expect(games.allSatisfy { $0.setting == 1067 && $0.style == "tricky" })
        #expect(games.map(\.ended) == [1_800_000_010_000, 1_800_000_020_000, 1_800_000_030_000])
        #expect(try await database.strengthRows().games == games)

        try await database.setDeleted("won", true)
        #expect(try await database.progressRows().games.map(\.id) == ["lost", "drawn"])
    }

    /// Without a side, a known result or a single move there's nothing to count.
    @Test func damagedGamesDoNotCount() async throws {
        let database = try await open()
        func game(_ id: String, log: String, you: String = #"["w", [0, ""]]"#, played: String = #"[1800000000000, "b"]"#) -> String {
            #"{"v": 1, "id": "\#(id)", "of": null, "kind": "computer", "begun": null, "start": null, "white": {}, "black": {"engine": "maia3-23m-1", "setting": 1067, "label": 1000}, "log": "\#(log)", "aids": [], "played": \#(played), "notes": {"you": \#(you)}, "del": null}"#
        }
        let bodies = ["good": game("good", log: "e2e4 e7e5 1-0:resignation"),
                      "timeless": game("timeless", log: "e2e4 e7e5 1-0:resignation", played: "null"),
                      "far": game("far", log: "e2e4 e7e5 1-0:resignation", played: #"[9223372036854775807, "b"]"#),
                      "no side": game("no side", log: "e2e4 e7e5 1-0:resignation", you: "null"),
                      "odd result": game("odd result", log: "e2e4 e7e5 2-0:resignation"),
                      "no move": game("no move", log: "1-0:resignation"),
                      "cut off": #"{"v": 1, "id": "cut off", "lo"#]
        for (id, body) in bodies { try await put("game-" + id, kind: 1, body, in: database) }
        try await database.pool.write { try GameDatabase.rebuildLists($0) }
        let games = try await database.progressRows().games
        // A time that can't be true is no time.
        #expect(Dictionary(uniqueKeysWithValues: games.map { ($0.id, $0.ended) }) == ["good": 1_800_000_000_000, "timeless": 0, "far": 0])
    }
}
