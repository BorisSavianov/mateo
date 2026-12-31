import BoardUI
import ChessCore
@testable import MateoTest
@testable import Review
import Testing

private func moves(_ text: String) -> [Move] { text.split(separator: " ").map { Move(uci: String($0))! } }

@MainActor @Suite struct ReadingModelTests {
    private actor Count {
        var asked = 0
        func add() { asked += 1 }
    }

    private struct NoEngine: Error {}

    private static let quiet = [ScoredLine(score: .centipawns(30), moves: moves("g1f3 g8f6"))]
    private static let fork = "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1"

    private func model(isOpening: Bool = false, _ ask: @escaping ReadingModel.Ask = { _ in quiet }) -> ReadingModel {
        ReadingModel(ask: ask) { _ in isOpening }
    }

    @Test func beforeTheFirstMoveIsTheOpeningToo() {
        #expect(ReadingModel.inOpening(.start, names: nil))
        #expect(!ReadingModel.inOpening(try! Position(fen: Self.fork), names: nil))
    }

    @Test func openingItSearchesAndTells() async {
        let model = model()
        model.open(.start, played: nil, stored: nil)
        #expect(model.state == .searching && model.notes == nil)
        await model.settled()
        #expect(model.state == .open(Reading(.start, lines: Self.quiet)))
        #expect(model.notes?.numbers == [Square("g1")!: 1, Square("b1")!: 2])
    }

    @Test func beforeYouAnswerTheLineDoesNotOrderTheFacts() {
        let model = model()
        // The line brings the g1 knight out, so told in full that knight comes first: it would point to the move.
        model.open(.start, played: nil, stored: Self.quiet, hidesAnswer: true)
        #expect(model.shown?.facts == Reading(.start, lines: []).facts)
        #expect(model.notes?.numbers[Square("g1")!] == nil)
        model.open(.start, played: nil, stored: Self.quiet)
        #expect(model.shown?.facts == Reading(.start, lines: Self.quiet).facts && model.notes?.numbers[Square("g1")!] == 1)
    }

    @Test func keptLinesAreNotSearchedAgain() async {
        let count = Count()
        let model = model { _ in
            await count.add()
            return []
        }
        model.open(.start, played: nil, stored: Self.quiet)
        #expect(model.state == .open(Reading(.start, lines: Self.quiet)))
        await model.settled()
        let asked = await count.asked
        #expect(asked == 0)
    }

    @Test func whereTheAnswerNeedsNoEngineNoneIsAsked() async {
        let count = Count()
        let model = model(isOpening: true) { _ in
            await count.add()
            return []
        }
        model.open(.start, played: nil, stored: nil)
        await model.settled()
        let asked = await count.asked
        #expect(model.state == .open(Reading(.start, lines: [], inOpeningList: true)) && asked == 0)
    }

    @Test func withoutAnEngineTheBoardStillSpeaks() async {
        let model = model { _ in throw NoEngine() }
        model.open(.start, played: nil, stored: nil)
        await model.settled()
        #expect(model.state == .engineFailed(Reading(.start, lines: [])))
        #expect(model.notes != nil)
    }

    @Test func theLastPositionAskedAboutWins() async throws {
        let model = model { position in
            try await Task.sleep(for: .milliseconds(position == .start ? 80 : 1))
            return []
        }
        let other = try Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
        model.open(.start, played: nil, stored: nil)
        model.open(other, played: nil, stored: nil)
        await model.settled()
        try await Task.sleep(for: .milliseconds(150))
        #expect(model.state == .open(Reading(other, lines: [])))
    }

    @Test func closingWhileSearchingStaysClosed() async throws {
        let model = model { _ in
            try? await Task.sleep(for: .milliseconds(30))
            return []
        }
        model.open(.start, played: nil, stored: nil)
        model.close()
        try await Task.sleep(for: .milliseconds(100))
        #expect(model.state == .closed && model.notes == nil)
    }

    @Test func itOpensByItselfOnlyWhereNothingIsForced() async throws {
        let position = try Position(fen: Self.fork)
        let line = [ScoredLine(score: .centipawns(500), moves: moves("b5c7 e8d7 c7a8 d7c6"))]
        let model = model()
        model.open(position, played: nil, stored: line, onlyIfQuiet: true)
        await model.settled()
        #expect(model.state == .closed)
        model.open(position, played: nil, stored: line)
        #expect(model.state != .closed)
    }

    @Test func nothingShowsWhileItLooksOnItsOwn() async {
        let model = model()
        model.open(.start, played: nil, stored: nil, onlyIfQuiet: true)
        #expect(model.state == .closed)
        await model.settled()
        #expect(model.state == .open(Reading(.start, lines: Self.quiet)))
    }
}
