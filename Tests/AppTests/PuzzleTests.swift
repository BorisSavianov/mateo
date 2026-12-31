import BoardUI
import ChessCore
import Foundation
import Storage
import Review
import Testing
import Training
@testable import MateoTest

/// Attempts in memory, stamped in the order they come.
actor MemoryPractice: PracticeStore {
    var kept: Practice
    var day: LocalDay
    init(_ kept: Practice = Practice(), day: String = "2027-01-05") {
        self.kept = kept
        self.day = LocalDay(day)!
    }

    func practice() -> Practice { kept }
    func add(_ note: AttemptNote) {
        kept.attempts.append(Attempt(puzzle: note.card.id, rating: note.card.rating, deviation: note.card.deviation, solved: note.solved, wrong: note.wrong,
                                     milliseconds: note.milliseconds, kind: note.card.kind, stamp: Stamp(kept.attempts.count + 10, "a"), day: day))
    }
    func chooseStart(_ rating: Int) { kept.starts.append(ChosenStart(rating: rating, stamp: Stamp(kept.starts.count, "a"))) }
}

@MainActor @Suite struct PuzzleTests {
    static let collection = try! PuzzleCollection(contentsOf: Bundle.main.url(forResource: "TestCollection", withExtension: "sqlite")!)
    /// The king steps into the corner, and the rook mates on the back rank.
    static let mate = PuzzleCard(id: "a", fen: "3r2k1/5ppp/8/8/8/8/5PPP/3R2K1 b - - 0 1", line: "g8h8 d1d8", opponentMovesFirst: true, rating: 1000, deviation: 80, patterns: ["backRankMate"], kind: .session)

    func until(_ what: Comment, _ done: () -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(5)
        while !done() {
            try #require(ContinuousClock.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    static func move(_ text: String) -> Move { Move(uci: text)! }

    @Test func solvingAtOnce() async throws {
        var notes: [AttemptNote] = []
        let board = BoardController()
        let session = PuzzleSession([Self.mate], board: board, rest: .zero) { notes.append($0); return RatingChange(before: 1000, after: 1030) }
        #expect(session.you == .white && session.stage == .waiting && board.movers.isEmpty)
        try await until("your move") { session.stage == .yourMove }
        board.play(Self.move("d1d8"))
        #expect(session.stage == .solved && session.results == [true] && session.solution == ["Rxd8#"])
        try await until("the rating") { session.change != nil }
        #expect(notes.map(\.solved) == [true] && notes[0].wrong == nil)
        session.next()
        #expect(session.stage == .finished && session.whole == RatingChange(before: 1000, after: 1030))
    }

    @Test func aWrongMoveStaysUntilTakenBackAndCountsOnce() async throws {
        var notes: [AttemptNote] = [], heard: [BoardSound] = []
        let board = BoardController()
        let session = PuzzleSession([Self.mate], board: board, rest: .zero) { notes.append($0); return nil }
        session.hear = { heard += $0 }
        try await until("your move") { session.stage == .yourMove }
        let before = board.game
        board.play(Self.move("d1d7"))
        #expect(session.stage == .wrong && board.movers.isEmpty && board.game != before)
        // Without an engine there is nothing to say about it, and you can still take it back.
        #expect(session.verdict == nil)
        session.takeBack()
        #expect(session.stage == .yourMove && board.game == before && board.movers == [.white])
        board.play(Self.move("d1d2"))
        session.takeBack()
        board.play(Self.move("d1d8"))
        #expect(session.stage == .solved && session.results == [false])
        try await until("the note") { !notes.isEmpty }
        #expect(notes.count == 1 && notes[0].wrong == "d1d7" && !notes[0].solved && heard == [.wrong, .wrong, .solved])
    }

    @Test func aWrongMoveIsNamedAndAnswered() async throws {
        let board = BoardController()
        let session = PuzzleSession([Self.mate], board: board, rest: .zero, check: { position in
            guard let first = position.legalMoves().first else { throw CancellationError() }
            // White is winning at the start, and level once the rook has left the back rank.
            return ScoredLine(score: .centipawns(position.piece(on: Square("d1")!) == nil ? 0 : 900), moves: [first])
        }) { _ in nil }
        try await until("your move") { session.stage == .yourMove }
        board.play(Self.move("d1d2"))
        try await until("the verdict") { session.verdict != nil }
        #expect(session.verdict?.name == .blunder && board.notes?.arrows.isEmpty == false)
        session.takeBack()
        #expect(session.verdict == nil && board.notes == nil)
    }

    @Test func aHintCountsAsMissedOnceAndClimbs() async throws {
        var notes: [AttemptNote] = []
        let board = BoardController()
        let session = PuzzleSession([Self.mate], board: board, rest: .zero) { notes.append($0); return nil }
        // Before it's your turn there is nothing to help with.
        session.showHint()
        #expect(session.hints == nil)
        try await until("your move") { session.stage == .yourMove }
        session.showHint()
        session.showHint()
        #expect(session.hints?.rung == 2 && board.hint == .init(from: Square("d1")!) && session.results == [false])
        session.showHint()
        session.showHint()
        #expect(board.hint == .init(from: Square("d1")!, to: Square("d8")!) && !session.canHint)
        board.play(Self.move("d1d8"))
        #expect(session.stage == .solved && session.hints == nil)
        try await until("the note") { !notes.isEmpty }
        #expect(notes.count == 1 && notes[0].wrong == nil && !notes[0].solved)
    }

    @Test func theSolutionPlaysItselfAndCountsAsMissed() async throws {
        var notes: [AttemptNote] = []
        let board = BoardController(), session = PuzzleSession([Self.mate], board: board, rest: .zero) { notes.append($0); return nil }
        try await until("your move") { session.stage == .yourMove }
        session.showSolution()
        #expect(session.stage == .shown && session.results == [false])
        try await until("the mate") { board.game.outcome?.reason == .checkmate }
        #expect(notes.count == 1 && notes[0].wrong == nil && !notes[0].solved)
        session.lookAgain()
        try await until("the mate again") { board.game.moves.count == 2 }
    }

    @Test func aDamagedPuzzleIsPassedOver() async throws {
        let broken = PuzzleCard(id: "x", fen: Self.mate.fen, line: "a1a1", opponentMovesFirst: true, kind: .session)
        let session = PuzzleSession([broken, Self.mate], board: BoardController(), rest: .zero) { _ in nil }
        #expect(session.index == 1)
        #expect(PuzzleSession([broken], board: BoardController(), rest: .zero) { _ in nil }.stage == .finished)
    }

    @Test func theRatingIsOfferedToTheLeaderboardOnlyOnceAPuzzleHasCounted() async throws {
        let store = MemoryPractice(), model = PuzzlesModel(collection: Self.collection, store: store, rest: .zero, today: { LocalDay("2027-01-05")! })
        var sent: [Int] = []
        model.onRated = { sent.append($0) }
        await model.refresh()
        await model.chooseStart(1000)
        #expect(sent.isEmpty)
        model.start(.ten)
        let session = try #require(model.session)
        try await until("your move") { session.stage == .yourMove }
        session.showSolution()
        try await until("the rating") { session.change != nil }
        #expect(sent == [try #require(session.change).after])
    }

    @Test func practiceIsTenOfAThemeAndKeepsNothing() async throws {
        let store = MemoryPractice(), model = PuzzlesModel(collection: Self.collection, store: store, rest: .zero, today: { LocalDay("2027-01-05")! })
        await model.practise("fork")
        let session = try #require(model.session)
        #expect(session.cards.count == 10 && session.cards.allSatisfy { $0.isPractice && $0.patterns.contains("fork") })
        try await until("your move") { session.stage == .yourMove }
        session.showSolution()
        try await Task.sleep(for: .milliseconds(50))
        #expect(await store.kept.attempts.isEmpty)
        #expect(session.change == nil && !model.asksStart)
    }

    @Test func aWholeSessionOfTen() async throws {
        let store = MemoryPractice(), model = PuzzlesModel(collection: Self.collection, store: store, rest: .zero, today: { LocalDay("2027-01-05")! })
        await model.refresh()
        #expect(model.overview?.needsStart == true && model.overview?.next.count == 10)
        model.start(.ten)
        #expect(model.asksStart && model.session == nil)
        await model.chooseStart(1000)
        let session = try #require(model.session)
        #expect(session.cards.allSatisfy { (500...1200).contains($0.rating ?? 0) })
        for (number, card) in session.cards.enumerated() {
            try await until("your move") { session.stage == .yourMove }
            let mine = card.line.split(separator: " ").dropFirst().enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
            if number == 4 { session.showSolution() } else {
                for (index, move) in mine.enumerated() {
                    if index > 0 { try await until("your move") { session.stage == .yourMove } }
                    model.board.play(Self.move(String(move)))
                }
            }
            #expect(session.isOver)
            try await until("the rating") { session.change != nil }
            session.next()
        }
        #expect(session.stage == .finished && session.solvedCount == 9)
        let after = try #require(session.whole)
        #expect(after.before == 1000 && after.after > 1000)
        await model.leave()
        #expect(model.overview?.rating == after.after && Set(model.overview!.next.map(\.id)).isDisjoint(with: session.cards.map(\.id)))
        #expect(model.overview?.missed.isEmpty == true) // it returns after three days
    }

    @Test func missedOnesReturnAndTodaysIsDoneOnce() async throws {
        let store = MemoryPractice(day: "2027-01-02")
        let early = PuzzlesModel(collection: Self.collection, store: store, rest: .zero, today: { LocalDay("2027-01-02")! })
        await store.chooseStart(1000)
        await early.refresh()
        #expect(early.overview?.daily?.id == Self.collection.dailyList[1] && early.overview?.dailySolved == nil)
        early.start(.daily)
        early.session?.showSolution()
        try await until("saved") { early.session?.change != nil }
        await early.leave()
        #expect(early.overview?.dailySolved == false && early.cards(.daily).isEmpty && early.cards(.missed).isEmpty)
        let later = PuzzlesModel(collection: Self.collection, store: store, rest: .zero, today: { LocalDay("2027-01-05")! })
        await later.refresh()
        #expect(later.cards(.missed).map(\.id) == [Self.collection.dailyList[1]] && later.cards(.missed)[0].kind == .again)
    }

    @Test func yourOwnPuzzlesNeedNoCollection() async throws {
        let own = PuzzleCard(id: "g:7", fen: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1", line: "d1d8", opponentMovesFirst: false, kind: .own)
        let model = PuzzlesModel(collection: nil, store: MemoryPractice(Practice(own: [own])), rest: .zero, today: { LocalDay("2027-01-05")! })
        await model.refresh()
        #expect(!model.hasCollection && model.cards(.own) == [own] && model.cards(.ten).isEmpty)
        model.start(.own)
        #expect(model.session?.stage == .yourMove && !model.asksStart)
        model.board.play(Self.move("d1d8"))
        #expect(model.session?.stage == .solved)
        await model.leave()
    }

    @Test func everyPatternHasAName() {
        for pattern in ["fork", "pin", "backRankMate", "xRayAttack", "zugzwang"] { #expect(PatternNames.name(pattern) != nil) }
        #expect(PatternNames.list(["fork", "mateIn1", "pin"]) == "Fork, Pin" && PatternNames.list([]) == nil)
    }
}

@MainActor @Suite struct SectionTests {
    @Test func goingToASectionKeepsTheGame() async throws {
        let app = AppModel(opponent: { _, _ in ScriptedOpponent("e7e5") })
        await app.open()
        app.choice.side = .white
        app.startGame()
        app.board.play(PuzzleTests.move("e2e4"))
        app.go(to: .puzzles)
        let end = ContinuousClock.now + .seconds(5)
        while app.section != .puzzles { try #require(ContinuousClock.now < end); try await Task.sleep(for: .milliseconds(5)) }
        #expect(app.place == .play && app.game == nil && app.unfinished.count == 1)
    }
}

/// The same through the app's own database.
@Suite struct DatabasePracticeTests {
    @Test func attemptsAndTheStartComeBack() async throws {
        let folder = URL.temporaryDirectory.appending(path: "Practice-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let database = try await GameDatabase.open(in: folder, keptDeviceID: nil, hasKeychain: false), store = DatabasePractice(database: database)
        try await store.chooseStart(950)
        let card = PuzzleCard(id: "t0001", fen: "", line: "", opponentMovesFirst: true, rating: 1010, deviation: 80, kind: .daily)
        try await store.add(AttemptNote(card: card, solved: false, wrong: "e2e4", milliseconds: 31_000))
        try await store.add(AttemptNote(card: PuzzleCard(id: "g:7", fen: "", line: "", opponentMovesFirst: false, kind: .own), solved: true, wrong: nil, milliseconds: 5))
        let practice = try await store.practice()
        #expect(practice.starts.map(\.rating) == [950])
        let attempts = practice.attempts.sorted { $0.stamp < $1.stamp }
        #expect(attempts.map(\.puzzle) == ["t0001", "g:7"] && attempts.map(\.kind) == [.daily, .own])
        #expect(attempts[0].rating == 1010 && attempts[0].deviation == 80 && attempts[0].wrong == "e2e4" && !attempts[0].solved && attempts[0].milliseconds == 31_000)
        #expect(attempts[1].rating == nil && attempts[1].solved && attempts[0].day == LocalDay(Date(), in: .current))
        #expect(practice.own.isEmpty)
    }
}
