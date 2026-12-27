import ChessCore
import Foundation
import Review
import Storage
import Training
import Testing
@testable import MateoTest

/// Every position is a little better for White, and the first legal moves are the best ones.
private struct Level20: ReviewEngine {
    var wait = Duration.zero

    func lines(of position: Position, count: Int, nodes: Int) async throws -> [ScoredLine] {
        try await Task.sleep(for: wait)
        return position.legalMoves().prefix(count).map { ScoredLine(score: .centipawns(20), moves: [$0]) }
    }
}

private struct Nobody: ReviewPlayers {
    func chances(after positions: [Position], player: Int, opponent: Int) async throws -> [Move: Double] { [:] }
}

private struct NoEngine: Error {}

/// The part of a review that the app holds: who plays at what level, what a record keeps, and one game's review
/// from opening it to the end, with stops in between.
@MainActor @Suite struct ReviewModelTests {
    let folder = URL.temporaryDirectory.appending(path: "ReviewModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    static let mate = "e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7 1-0:checkmate"

    func app() async throws -> (AppModel, GameDatabase) {
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent("") })
        await app.open()
        return (app, try #require(app.database))
    }

    func game(in database: GameDatabase, moves: String = mate, human: Side = .white) async throws -> GameRecord {
        let record = GameRecord.againstComputer(begun: .now, clock: "600+0", human: human,
                                                computer: ComputerPlayer(setting: 1067, label: 1000, pace: "natural"))
        try await database.savePlay(of: record, log: moves, left: moves.split(separator: " ").map { _ in nil }, now: nil)
        return try #require(try await database.game(record.id))
    }

    func model(_ record: GameRecord, _ app: AppModel, wait: Duration = .zero) -> ReviewModel {
        ReviewModel(record: record, database: app.database, names: app.names) {
            ReviewTools(engine: Level20(wait: wait), players: Nobody(), close: {})
        }
    }

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(20)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func yourLevelIsTheOneShownForTheComputerUntilYouGiveARating() async throws {
        let (_, database) = try await app()
        let white = try await game(in: database)
        #expect(ReviewLevels.levels(of: white, yours: nil) == [1230, 1067])
        #expect(ReviewLevels.levels(of: white, yours: 1500) == [1620, 1067])
        let black = try await game(in: database, human: .black)
        #expect(ReviewLevels.levels(of: black, yours: nil) == [1067, 1230])
    }

    @Test func fromTenGamesOnYourLevelIsTheAppsOwnEstimate() async throws {
        let (app, database) = try await app()
        for index in 0..<10 { _ = try await game(in: database, human: index % 2 == 0 ? .white : .black) }
        let estimate = try #require(StrengthEstimate(try await database.strengthRows()).rating)
        let record = try await game(in: database), review = model(record, app)
        await review.load()
        try await until("the review ends") { review.state == .finished }
        await review.finishSaving()
        let now = try #require(StrengthEstimate(try await database.strengthRows()).rating)
        #expect(estimate > 0 && review.level[0] == ReviewLevels.levels(of: record, yours: now)[0])
        #expect(review.level[0] != 1230)
    }

    @Test func itSaysWhenItRunsAndWhenItStops() async throws {
        let (app, database) = try await app()
        let review = model(try await game(in: database), app)
        var told: [Bool] = []
        review.onRunning = { told.append($0) }
        await review.load()
        try await until("the review ends") { review.state == .finished }
        #expect(told == [true, false])
    }

    @Test func aReviewRunsToItsEndAndIsKeptInTheGame() async throws {
        let (app, database) = try await app()
        let record = try await game(in: database)
        let review = model(record, app)
        await review.load()
        try await until("the review ends") { review.state == .finished }
        await review.finishSaving()
        #expect(review.done == 7 && review.chances.count == 8)
        #expect(review.notation == ["e4", "e5", "Bc4", "Nc6", "Qh5", "Nf6", "Qxf7#"])

        let stored = try #require(try await database.game(record.id))
        #expect(stored.reviewToGoOnWith != nil)
        // It opens again as it was, and asks for no engine.
        let again = ReviewModel(record: stored, database: database, names: app.names) { throw NoEngine() }
        await again.load()
        #expect(again.state == .finished && again.figures == review.figures && again.review == review.review)

        let figures = ListFigures(stored, names: app.names)
        #expect(figures.graph?.count == 8 && figures.graph?.last == 100)
        #expect(figures.opening == "C23 Bishop's Opening")
        #expect(figures.accuracyWhite == nil) // ten moves a side are needed
    }

    @Test func aStoppedReviewGoesOnAndEndsTheSame() async throws {
        let (app, database) = try await app()
        let whole = model(try await game(in: database), app)
        await whole.load()
        try await until("the review ends") { whole.state == .finished }

        let record = try await game(in: database)
        let stopped = model(record, app, wait: .milliseconds(30))
        await stopped.load()
        try await until("some positions") { stopped.figures.scores.count > 2 }
        await stopped.pause(.you)
        #expect(stopped.state == .stopped(.you) && stopped.figures.scores.count < 8)
        // What was done is in the record, and another screen goes on from it.
        let kept = try #require(try await database.game(record.id))
        #expect(kept.reviewToGoOnWith?.scores.count == stopped.figures.scores.count)
        let again = model(kept, app)
        await again.load()
        try await until("the review ends") { again.state == .finished }
        #expect(again.figures == whole.figures && again.review == whole.review)
    }

    @Test func aPauseEndsOnlyWithWhatCausedIt() async throws {
        let (app, database) = try await app()
        let review = model(try await game(in: database), app, wait: .milliseconds(30))
        await review.pause(.game) // before anything was read
        await review.load()
        #expect(review.state == .stopped(.game))
        review.resume(after: .away)
        #expect(review.state == .stopped(.game))
        review.resume(after: .game)
        #expect(review.state == .running)
        await review.temperature(.critical)
        #expect(review.state == .stopped(.hot))
        await review.temperature(.nominal)
        #expect(review.state == .stopped(.hot)) // you continue it
        review.resume()
        try await until("the review ends") { review.state == .finished }
    }

    @Test func aReviewThatCannotStartSaysSo() async throws {
        let (app, database) = try await app()
        let review = ReviewModel(record: try await game(in: database), database: database, names: app.names) { throw NoEngine() }
        await review.load()
        try await until("it fails") { review.state == .failed }
    }
}
