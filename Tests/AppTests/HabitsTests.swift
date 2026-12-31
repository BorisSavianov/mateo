import ChessCore
import Foundation
import Review
import Storage
import Testing
@testable import MateoTest

/// What keeps happening, from reviews as the database keeps them.
@MainActor @Suite struct HabitListTests {
    let folder = URL.temporaryDirectory.appending(path: "HabitListTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    /// The fool's mate, with a review whose figures say what an engine would: 2.g4 lets Black mate at once.
    private func game(in database: GameDatabase, human: Side, finished: Bool = true) async throws -> String {
        let moves = "f2f3 e7e5 g2g4 d8h4 0-1:checkmate"
        let record = GameRecord.againstComputer(begun: .now, clock: "600+0", human: human,
                                                computer: ComputerPlayer(setting: 1067, label: 1000, pace: "natural"))
        try await database.savePlay(of: record, log: moves, left: moves.split(separator: " ").map { _ in nil }, now: nil)
        let saved = try #require(try await database.game(record.id))
        func line(_ uci: String) -> [Move] { [Move(uci: uci)!] }
        let settings = ReviewSettings()
        let review = StoredReview(
            moves: saved.logFingerprint, size: [settings.firstNodes, settings.secondNodes], level: [1000, 1000],
            scores: [.centipawns(20), .centipawns(-100), .centipawns(-100), .mate(-1)].map { StoredReview.Scores(best: $0, second: nil) } + [nil],
            lines: [line("e2e4"), line("e7e5"), line("b1c3"), line("d8h4"), []],
            found: Array(repeating: [100, 200], count: 4), puzzles: finished ? [] : nil)
        try await database.saveReview(review, of: saved.id)
        return saved.id
    }

    @Test func onlyYourSideCountsAndOnlyFinishedReviews() async throws {
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent("") })
        await app.open()
        let database = try #require(app.database)
        let first = try await game(in: database, human: .white)
        let second = try await game(in: database, human: .white)
        _ = try await game(in: database, human: .black)
        _ = try await game(in: database, human: .white, finished: false)

        let list = try await HabitList.read(database, names: nil)
        #expect(list.habits.games == 3)
        let group = try #require(list.habits.groups.first)
        #expect(list.habits.groups.count == 1 && group.habit == .allowsMate)
        #expect(Set(group.moments.map(\.game)) == [first, second] && group.moments.allSatisfy { $0.halfMove == 3 })
        // 1.f3 gave something away, and the board proves no reason for it.
        #expect(list.habits.unexplained == 2)
        #expect(list.listed[group.moments[0]]?.title == "2.g4 was a blunder")
        #expect(list.listed[group.moments[0]]?.detail.isEmpty == false)
    }
}
