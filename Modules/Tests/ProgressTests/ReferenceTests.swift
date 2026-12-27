import Engines
import Foundation
import GRDB
@testable import Storage
import Testing
import Training

/// One made-up history with the figures a separate program worked out from the same records
/// (`Scripts/make-progress-reference.py`).
struct Reference: Sendable, CustomTestStringConvertible {
    let json: JSON
    var testDescription: String { json["name"]!.string! }

    static let all: [Reference] = {
        let url = Bundle.module.url(forResource: "progress", withExtension: "json", subdirectory: "Fixtures")!
        return try! JSON(Data(contentsOf: url)).array!.map(Reference.init)
    }()

    var records: [(name: String, kind: Int, body: Data)] {
        json["games"]!.array!.map { ("game-\($0["id"]!.string!)", 1, $0.data) }
            + json["days"]!.array!.map { ("day-\($0["device"]!.string!)-\($0["day"]!.string!.replacing("-", with: ""))", 2, $0.data) }
    }

    var patterns: [String: Set<String>] {
        guard case .object(let all) = json["patterns"]! else { return [:] }
        return all.mapValues { Set($0.array!.map { $0.string! }) }
    }
}

extension JSON {
    var number: Double { if case .double(let value) = self { value } else { Double(int!) } }
}

/// A database in a folder of its own, removed afterwards.
final class TestDatabase: Sendable {
    let folder = FileManager.default.temporaryDirectory.appending(path: "mateo-\(UUID().uuidString)"), database: GameDatabase
    init() async throws { database = try await GameDatabase.open(in: folder, keptDeviceID: nil) }
    deinit { try? FileManager.default.removeItem(at: folder) }

    /// Records as they come from iCloud, and the lists worked out from them.
    func add(_ records: [(name: String, kind: Int, body: Data)]) async throws {
        try await database.pool.write { db in
            for record in records {
                try db.execute(sql: "insert or replace into record (name, kind, body, unsent, edit) values (?, ?, ?, 0, 1)",
                               arguments: [record.name, record.kind, record.body])
            }
            try GameDatabase.rebuildLists(db)
        }
    }
}

@Suite struct ReferenceTests {
    private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= 1e-7 }

    @Test func thereAreSixHistories() { #expect(Reference.all.count == 6) }

    @Test(arguments: Reference.all) func theFiguresMatchTheSeparateCalculation(reference: Reference) async throws {
        let expected = reference.json["expected"]!, store = try await TestDatabase()
        try await store.add(reference.records)
        let rows = try await store.database.progressRows()
        let figures = ProgressFigures(rows, patterns: reference.patterns), strength = figures.strength

        #expect(strength.games == expected["games"]?.int && strength.missingGames == expected["missing"]?.int)
        #expect(close(strength.onAppsScale.rating, expected["rating"]!.number) && close(strength.onAppsScale.deviation, expected["deviation"]!.number))
        #expect(close(strength.shift, expected["shift"]!.number))
        #expect(strength.range.map { [$0.lowerBound, $0.upperBound] } == expected["range"]?.array?.compactMap(\.int))
        #expect(StrengthEstimate(try await store.database.strengthRows()) == strength)

        let offered = ComputerOpponent.strengths(shift: strength.shift)
        #expect(offered == expected["offered"]?.array?.compactMap(\.int))
        #expect(strength.suggestedOpponent(among: offered) == expected["suggested"]?.int)
        for label in expected["labels"]!.array! {
            let parts = label.array!, style = Style(rawValue: parts[1].string!)!
            #expect(ComputerOpponent.label(ofSetting: parts[0].int!, style: style, shift: strength.shift) == parts[2].int)
        }
        for setting in expected["settings"]!.array! {
            let parts = setting.array!, style = Style(rawValue: parts[1].string!)!
            #expect(ComputerOpponent.setting(forLabel: parts[0].int!, style: style, shift: strength.shift) == parts[2].int)
        }

        #expect(figures.puzzleRating == expected["puzzleRating"]?.int)
        #expect(figures.curve.map { [.string($0.day.description), .int($0.rating)] } == expected["curve"]!.array!.map { $0.array! })
        #expect(figures.themes.map { [.string($0.name), .int($0.tried), .int($0.solved), .int($0.percent)] } == expected["themes"]!.array!.map { $0.array! })
        #expect(figures.practised.sorted().map(\.description) == expected["practised"]!.array!.map { $0.string! })
        for entry in expected["months"]!.array! {
            let month = figures.practice(inMonthOf: LocalDay(entry["month"]!.string! + "-15")!)
            #expect(month.count == entry["count"]?.int && month.practised.count == entry["length"]?.int && month.firstWeekday == entry["weekday"]?.int)
        }
    }

    /// Two devices with the same records show the same figures, whatever came first and in how many parts.
    @Test(arguments: Reference.all) func bothDevicesShowTheSame(reference: Reference) async throws {
        let one = try await TestDatabase(), other = try await TestDatabase(), records = reference.records
        try await one.add(records)
        let half = records.count / 2
        try await other.add(Array(records[half...].reversed()))

        // Half-synced, the figures are what this half gives.
        let partly = ProgressFigures(try await other.database.progressRows(), patterns: reference.patterns)
        #expect(partly.puzzleRating.map { (400...3000).contains($0) } ?? true)
        #expect((400...3000).contains(partly.strength.onAppsScale.rating) && (75...350).contains(partly.strength.onAppsScale.deviation))

        try await other.add(Array(records[..<half].reversed()))
        #expect(ProgressFigures(try await other.database.progressRows(), patterns: reference.patterns)
            == ProgressFigures(try await one.database.progressRows(), patterns: reference.patterns))
    }
}
