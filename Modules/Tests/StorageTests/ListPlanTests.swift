import Foundation
import GRDB
@testable import Storage
import Synchronization
import Testing

/// How saving finds a game's line in the search table. Only a row number finds it at once: by any other column the
/// whole table is read, and rebuilding the lists of 20,000 games then takes many minutes instead of seconds.
@Suite struct ListPlanTests {
    private final class Statements: Sendable {
        let sql = Mutex<[String]>([])
    }

    @Test func aLineOfTheSearchTableIsFoundByItsRowNumber() async throws {
        let library = GameLibraryTests(), database = try await library.filled(), seen = Statements()
        // Saving, rebuilding and both kinds of relisting go through here.
        try await database.pool.write { db in
            db.trace { event in
                if case .statement(let statement) = event { seen.sql.withLock { $0.append(statement.expandedSQL) } }
            }
        }
        try await database.setName("Me", on: [.chessCom], isYou: false)
        try await database.nameOpenings(library.openings())
        try await database.saveLinked(LinkStoreTests.official("a", log: "e2e4", left: "[null]"))
        try await database.removeLinked("a")

        let plans = try await database.pool.write { db in
            db.trace(options: [])
            return try seen.sql.withLock { $0 }
                .filter { $0.hasPrefix("delete from search where") || $0.hasPrefix("update search") }
                .flatMap { try Row.fetchAll(db, sql: "explain query plan " + $0).map { $0["detail"] as String } }
                .filter { $0.contains("VIRTUAL TABLE") }
        }
        #expect(plans.count >= 7) // three games relisted, their names, and one between devices
        // SQLite writes `0:=` when the table is asked for one row number.
        #expect(plans.allSatisfy { $0.hasSuffix(":=") }, "\(Set(plans))")
    }
}
