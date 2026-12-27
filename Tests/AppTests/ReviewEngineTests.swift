import ChessCore
import CryptoKit
import Foundation
import Review
import Storage
import Testing
#if os(iOS)
import UIKit
#endif
@testable import MateoTest

/// How many of the 120 real games to review. Outside the suite, whose attribute can't name its own members.
private let reviewGames = Int(ProcessInfo.processInfo.environment["MATEO_REVIEW_GAMES"] ?? "") ?? 0

/// Searches side by side, to compare with the app's own four.
private let width = Int(ProcessInfo.processInfo.environment["MATEO_REVIEW_WIDTH"] ?? "")

/// How often each game is reviewed. Once is enough to compare two devices.
private let passes = Int(ProcessInfo.processInfo.environment["MATEO_REVIEW_PASSES"] ?? "") ?? 2

/// Reviews with the app's own engines. They take minutes, so they run only when asked for, on a release build:
///
///     TEST_RUNNER_MATEO_REVIEW_GAMES=40 xcodebuild test -scheme MateoTest -configuration Release \
///         ENABLE_TESTABILITY=YES -only-testing:MateoTests/ReviewEngineTests …
///
/// Each line that starts with `M|` is a number or a result to keep.
@MainActor @Suite(.serialized, .enabled(if: reviewGames > 0))
struct ReviewEngineTests {
    private struct Real: Decodable { let moves: String }

    static func games(_ count: Int) throws -> [[Move]] {
        try JSONDecoder().decode([Real].self, from: Data(realGamesJSON.utf8)).prefix(count)
            .map { $0.moves.split(separator: " ").compactMap { Move(uci: String($0)) } }
    }

    private let engines = EngineLoaders()

    private func tools() async throws -> ReviewTools {
        try await ReviewTools.device(engines) { [engines] in await engines.release() }
    }

    private func run(_ moves: [Move], _ tools: ReviewTools) -> ReviewRun {
        var settings = ReviewSettings()
        if let width { settings.width = width }
        return ReviewRun(start: .start, moves: moves, levels: [1230, 1230], settings: settings, engine: tools.engine, players: tools.players)
    }

    private func labels(_ figures: ReviewFigures, _ moves: [Move]) throws -> [MoveLabel?] {
        try GameReview(figures.input(start: .start, moves: moves)).moves.map(\.label)
    }

    private static func seconds(_ duration: Duration) -> String {
        String(format: "%.2f", Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18)
    }

    @Test func theSameGamesGiveTheSameLabelsBothTimes() async throws {
        let games = try Self.games(reviewGames), tools = try await tools()
        #if os(iOS)
        // Left alone, the iPhone would lock itself, and iOS would end the test.
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }
        #endif
        // Two devices that print the same line gave every move the same label, and every position the same score.
        func fingerprint(_ words: [String]) -> String { SHA256.hash(data: Data(words.joined(separator: " ").utf8)).prefix(6).map { String(format: "%02x", $0) }.joined() }
        func names(_ labels: some Sequence<MoveLabel?>) -> [String] { labels.map { $0.map { "\($0)" } ?? "-" } }
        var first: [ReviewFigures] = []
        var times = Array(repeating: [Duration](), count: passes)
        for pass in 0..<passes {
            for (index, moves) in games.enumerated() {
                let start = ContinuousClock.now
                let figures = try await run(moves, tools).finish()
                times[pass].append(ContinuousClock.now - start)
                if pass == 0 {
                    first.append(figures)
                    print("M|game \(index), labels and scores|\(fingerprint(names(try labels(figures, moves)))) \(fingerprint(["\(figures.scores)"]))")
                } else {
                    #expect(try labels(figures, moves) == labels(first[index], moves), "game \(index)")
                    #expect(figures == first[index], "game \(index)")
                }
                print("M|game \(index), pass \(pass + 1), \(moves.count) half-moves, s|\(Self.seconds(times[pass][index]))")
            }
        }
        await tools.close()
        for (pass, all) in times.enumerated() {
            let sorted = all.sorted()
            print("M|pass \(pass + 1), median s|\(Self.seconds(sorted[sorted.count / 2]))")
            print("M|pass \(pass + 1), longest s|\(Self.seconds(sorted.last ?? .zero))")
        }
        let each = try zip(first, games).map { try labels($0, $1) }, labelled = each.joined()
        print("M|every label|\(fingerprint(names(labelled)))")
        print("M|every score|\(fingerprint(first.map { "\($0.scores)" }))")
        print("M|heat|\(ProcessInfo.processInfo.thermalState.rawValue)")
        for label in MoveLabel.allCases { print("M|\(label)|\(labelled.count { $0 == label })") }
    }

    @Test func stoppedAtRandomPointsAReviewEndsTheSame() async throws {
        var random = SystemRandomNumberGenerator()
        for (index, moves) in try Self.games(min(reviewGames, 3)).enumerated() {
            let tools = try await tools()
            let start = ContinuousClock.now
            let whole = try await run(moves, tools).finish()
            let length = ContinuousClock.now - start

            let kept = Kept()
            var stops = 0, waits: [Duration] = []
            var finished: ReviewFigures?
            while finished == nil {
                let work = run(moves, tools), from = await kept.figures
                let task = Task { try await work.finish(from) { await kept.keep($0) } }
                // Somewhere in the first third of the whole length, so that there are several stops.
                try await Task.sleep(for: length * Double.random(in: 0.02...0.33, using: &random))
                let asked = ContinuousClock.now
                task.cancel()
                do {
                    finished = try await task.value
                } catch {
                    waits.append(ContinuousClock.now - asked)
                    stops += 1
                }
            }
            await tools.close()
            #expect(finished == whole, "game \(index)")
            print("M|game \(index), stops|\(stops)")
            print("M|game \(index), longest stop s|\(Self.seconds(waits.max() ?? .zero))")
        }
    }

    private actor Kept {
        var figures = ReviewFigures()
        func keep(_ new: ReviewFigures) { figures = new }
    }

    /// Reviews of the first ten games in the app's own model, as the screen runs them.
    @Test func timeAndMemory() async throws {
        let folder = URL.temporaryDirectory.appending(path: "ReviewMeasure-\(UUID().uuidString)", directoryHint: .isDirectory)
        let app = AppModel(folder: folder, keeper: DeviceIDKeeper(service: "app.mateo.device.unit-test"), opponent: { _, _ in ScriptedOpponent("") })
        await app.open()
        let database = try #require(app.database)
        try await Task.sleep(for: .seconds(2))
        let before = Measurement.memory
        print("M|memory before MB|\(Int(before))")

        var after: [Double] = [], peak = before
        for (index, moves) in try Self.games(min(reviewGames, 10)).enumerated() {
            let record = GameRecord.againstComputer(begun: .now, clock: "600+0", human: .white,
                                                    computer: ComputerPlayer(setting: 1067, label: 1000, pace: "natural"))
            let words = moves.map(\.uci)
            try await database.savePlay(of: record, log: words.joined(separator: " "), left: words.map { _ in nil }, now: nil)

            let model = app.review(of: try #require(try await database.game(record.id)))
            let start = ContinuousClock.now
            var point: Duration?, labelled: Duration?, frozen = Duration.zero, last = ContinuousClock.now
            await model.load()
            while model.state != .finished {
                try #require(model.state == .running || model.state == .loading)
                try await Task.sleep(for: .milliseconds(5))
                // How much longer than asked the main thread took to come back.
                let now = ContinuousClock.now
                frozen = max(frozen, now - last - .milliseconds(5))
                last = now
                if point == nil, model.figures.scores.count > 0 { point = now - start }
                if labelled == nil, model.hasFirstPass { labelled = now - start }
                peak = max(peak, Measurement.memory)
            }
            let all = ContinuousClock.now - start
            await model.finishSaving()
            try await Task.sleep(for: .seconds(2))
            after.append(Measurement.memory)
            print("M|review \(index), \(moves.count) half-moves, first point s|\(Self.seconds(point ?? all))")
            print("M|review \(index), first labels s|\(Self.seconds(labelled ?? all))")
            print("M|review \(index), everything s|\(Self.seconds(all))")
            print("M|review \(index), main thread longest wait ms|\(Self.seconds(frozen * 1000))")
            print("M|review \(index), memory after MB|\(Int(Measurement.memory))")

            let opened = ContinuousClock.now
            let again = app.review(of: try #require(try await database.game(record.id)))
            await again.load()
            #expect(again.state == .finished && again.figures == model.figures)
            print("M|review \(index), opening it again s|\(Self.seconds(ContinuousClock.now - opened))")
        }
        print("M|memory, most during a review MB|\(Int(peak))")
        if let first = after.first, let last = after.last { print("M|memory growth over the reviews MB|\(Int(last - first))") }
    }
}
