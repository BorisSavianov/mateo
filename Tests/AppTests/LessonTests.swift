import BoardUI
import ChessCore
import Foundation
import Lessons
import Review
import Storage
import Testing
@testable import MateoTest

private actor MemoryLessons: LessonStore {
    var kept: [String: Int]
    init(_ kept: [String: Int] = [:]) { self.kept = kept }
    func solved(_ ids: [String]) -> [String: Int] { kept.filter { ids.contains($0.key) } }
    func set(_ id: String, solved: Int) { kept[id] = solved }
}

@MainActor @Suite struct LessonTests {
    private struct NoEngine: Error {}

    /// White mates on the back rank.
    private static let mate = "3r2k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"
    private static let position = LessonPosition(fen: mate, prompt: "Find it.", task: .find(answers: ["d1d8"], why: "The back rank is bare."))
    private static let lesson = Lesson(id: "test", part: .middlegame, title: "Test", idea: ["An idea."], positions: [position, position, position])

    private static func move(_ text: String) -> Move { Move(uci: text)! }

    /// White is winning while the rook stays on the back rank's file, and lost once it stands on a2.
    private static let fakeCheck: BetterMove.Check = { position in
        guard let first = position.legalMoves().first else { throw NoEngine() }
        let lost = position.piece(on: Square("a1")!) != nil
        return ScoredLine(score: .centipawns(lost ? -900 : 300), moves: [first])
    }

    private func session(from: Int = 0, check: @escaping BetterMove.Check = fakeCheck, saved: @escaping @MainActor (Int) async -> Void = { _ in }) -> LessonSession {
        LessonSession(Self.lesson, from: from, board: BoardController(), check: check, rest: .zero, save: saved)
    }

    @Test func theListedAnswerSolvesAndSaves() async {
        var saved: [Int] = []
        let session = session(saved: { saved.append($0) })
        #expect(session.stage == .yourMove && session.board.movers == [.white])
        session.board.play(Self.move("d1d8"))
        #expect(session.stage == .solved && session.board.movers.isEmpty)
        await session.settled()
        #expect(saved == [1])
        session.next()
        #expect(session.index == 1 && session.stage == .yourMove && session.board.game.moves.isEmpty)
    }

    @Test func anotherGoodMoveIsSaidToBeSoAndSavesNothing() async {
        var saved: [Int] = []
        let session = session(saved: { saved.append($0) })
        session.board.play(Self.move("d1d2"))
        #expect(session.stage == .checking)
        await session.settled()
        #expect(session.stage == .alsoGood && session.tried?.move == Self.move("d1d2") && saved.isEmpty)
        session.takeBack()
        #expect(session.stage == .yourMove && session.board.game.moves.isEmpty && session.board.movers == [.white])
    }

    @Test func aBadMoveStaysUntilTakenBack() async {
        let session = session()
        session.board.play(Self.move("d1a1"))
        await session.settled()
        guard case .wrong(let tried) = session.stage else { Issue.record("\(session.stage)"); return }
        #expect(!tried.counts && session.board.game.moves == [Self.move("d1a1")])
        session.takeBack()
        #expect(session.stage == .yourMove && session.board.game.moves.isEmpty && session.board.notes == nil)
    }

    @Test func hintsClimbTowardTheAnswer() {
        let session = session()
        session.showHint()
        #expect(session.hints?.move == Self.move("d1d8") && session.hints?.rung == 1 && session.board.hint == nil)
        session.showHint()
        #expect(session.board.hint == .init(from: Square("d1")!))
        session.showHint()
        #expect(session.board.hint == .init(from: Square("d1")!, to: Square("d8")) && !session.canHint)
    }

    @Test func aMoveThatCannotBeCheckedIsPutBack() async {
        let session = session(check: { _ in throw NoEngine() })
        session.board.play(Self.move("d1d2"))
        await session.settled()
        #expect(session.stage == .failed && session.board.game.moves.isEmpty && session.board.movers == [.white])
        session.board.play(Self.move("d1d8"))
        #expect(session.stage == .solved)
    }

    @Test func theLastPositionFinishesTheLesson() async {
        let session = session(from: 2)
        session.board.play(Self.move("d1d8"))
        session.next()
        #expect(session.stage == .finished && session.board.movers.isEmpty)
    }

    @Test func aLessonStartsAtItsFirstUnsolvedPosition() async {
        let store = MemoryLessons(["test": 2])
        let lessons = LessonsModel([Self.lesson], store: store, check: Self.fakeCheck)
        await lessons.refresh()
        #expect(lessons.solved == ["test": 2])
        lessons.start(Self.lesson)
        #expect(lessons.session?.index == 2)
        lessons.session?.board.play(Self.move("d1d8"))
        await lessons.leave()
        let kept = await store.kept
        #expect(kept == ["test": 3] && lessons.session == nil)
        // Once done it starts from the beginning, and doing it again takes nothing away.
        lessons.start(Self.lesson)
        #expect(lessons.session?.index == 0)
        lessons.session?.board.play(Self.move("d1d8"))
        await lessons.leave()
        #expect(lessons.solved == ["test": 3])
    }

    @Test func aLessonOpenedBeforeProgressIsReadTakesNothingAway() async {
        let store = MemoryLessons(["test": 2])
        let lessons = LessonsModel([Self.lesson], store: store, check: Self.fakeCheck)
        lessons.start(Self.lesson) // as from a reading, before the Learn screen has been seen
        lessons.session?.board.play(Self.move("d1d8"))
        await lessons.leave()
        let kept = await store.kept
        #expect(kept == ["test": 2])
    }

    @Test func aQuietHintSaysNothingAboutTheKindOfMove() {
        #expect(CoachWording.idea(.quiet) == "Nothing is won by force.", "the answer may be a capture")
    }

    // MARK: Playing a position out

    /// White, a pawn up with only the kings beside it.
    private static let pawnUp = "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"

    /// White is winning unless the king stands on f1. The reply is the other side's first legal move.
    private static let ending: BetterMove.Check = { position in
        guard let first = position.legalMoves().first else { throw NoEngine() }
        return ScoredLine(score: .centipawns(position.piece(on: Square("f1")!) == nil ? 900 : 0), moves: [first])
    }

    private func playing(_ goal: LessonPosition.Goal, check: @escaping BetterMove.Check = ending,
                         saved: @escaping @MainActor (Int) async -> Void = { _ in }) -> LessonSession {
        let position = LessonPosition(fen: Self.pawnUp, prompt: "Play it.", task: .playOut(goal))
        let lesson = Lesson(id: "play", part: .endgame, title: "Play", idea: [], positions: [position])
        return LessonSession(lesson, from: 0, board: BoardController(), check: check, rest: .zero, save: saved)
    }

    @Test func aGoodMoveIsAnswered() async {
        let session = playing(.queen)
        session.board.play(Self.move("e1d2"))
        #expect(session.stage == .checking && session.board.movers.isEmpty)
        await session.settled()
        #expect(session.stage == .yourMove && session.board.movers == [.white])
        #expect(session.board.game.moves.count == 2 && session.board.game.moves.first == Self.move("e1d2"))
    }

    @Test func aMoveThatThrowsItAwayCanBeTakenBack() async {
        let session = playing(.queen)
        session.board.play(Self.move("e1d2"))
        await session.settled()
        let before = session.board.game
        session.board.play(Self.move("d2e1"))
        await session.settled()
        session.board.play(Self.move("e1f1"))
        await session.settled()
        #expect(session.stage == .thrown && session.board.movers.isEmpty && session.canTakeBack)
        #expect(session.board.notes?.arrows.count == 1)
        session.takeBack()
        #expect(session.stage == .yourMove && session.board.game.moves.count == 4 && session.board.game.moves.starts(with: before.moves))
    }

    @Test func theGoalReachedSolvesIt() async {
        var saved: [Int] = []
        let held = playing(.hold(moves: 1), saved: { saved.append($0) })
        held.board.play(Self.move("e1d2"))
        await held.settled()
        #expect(held.stage == .solved && saved == [1] && held.board.game.moves.count == 2 && held.board.movers.isEmpty)
    }

    @Test func aReplyThatCannotBeFoundIsTriedAgain() async {
        actor Once {
            var failed = false
            func fails() -> Bool {
                defer { failed = true }
                return !failed
            }
        }
        let once = Once()
        let session = playing(.queen) { position in
            if await once.fails() { throw NoEngine() }
            return try await Self.ending(position)
        }
        session.board.play(Self.move("e1d2"))
        await session.settled()
        #expect(session.stage == .failed && session.board.game.moves.isEmpty && session.board.movers == [.white])
        session.board.play(Self.move("e1d2"))
        await session.settled()
        #expect(session.stage == .yourMove && session.board.game.moves.count == 2)
    }

    @Test func leavingStopsTheReply() async {
        let session = playing(.queen) { position in
            try await Task.sleep(for: .milliseconds(100))
            return try await Self.ending(position)
        }
        session.board.play(Self.move("e1d2"))
        session.leave()
        await session.settled()
        #expect(session.board.game.moves == [Self.move("e1d2")] && session.board.movers.isEmpty)
    }

    // MARK: From a reading to a lesson

    private nonisolated static let quiet = try! Position(fen: "r4rk1/ppp2ppp/8/8/8/8/PPP2PPP/R4RK1 w - - 0 1")
    private nonisolated static let rooks = try! Position(fen: "8/r4ppk/7p/P7/8/8/5PPP/1R4K1 w - - 0 1")
    private nonisolated static let pawns = try! Position(fen: "8/5pk1/6p1/7p/P6P/6P1/5PK1/8 w - - 0 1")

    nonisolated static var quietPosition: Position { quiet }

    struct Row: Sendable {
        var deed: Reading.Deed?
        var fact: Fact.Kind?
        var position = LessonTests.quietPosition
        let lesson: String
    }

    nonisolated static let rows: [Row] = [
        Row(deed: .bringsOut(.knight, from: Square("b1")!), fact: .space, lesson: "idle-piece"),
        Row(deed: .takesFile(3), lesson: "open-files"),
        Row(deed: .breaks(Move(uci: "c2c4")!), lesson: "pawn-breaks"),
        Row(deed: .gainsSpace, lesson: "space"),
        Row(deed: .trades(.knight, .bishop), lesson: "trades"),
        Row(deed: .kingComes, lesson: "wake-your-king"),
        Row(deed: .closesIn, lesson: "attack-the-king"),
        Row(deed: .pushesPasser(Square("a5")!), position: pawns, lesson: "passed-pawns"),
        Row(deed: .pushesPasser(Square("a5")!), position: rooks, lesson: "rook-endgames"),
        Row(fact: .idle, lesson: "idle-piece"),
        Row(fact: .openFile, lesson: "open-files"),
        Row(fact: .halfOpenFile, lesson: "open-files"),
        Row(fact: .pawnBreak, lesson: "pawn-breaks"),
        Row(fact: .space, lesson: "space"),
        Row(fact: .homeKing, lesson: "wake-your-king"),
        Row(fact: .bareKing, lesson: "attack-the-king"),
        Row(fact: .passedPawn, position: pawns, lesson: "passed-pawns"),
        Row(fact: .passedPawn, position: rooks, lesson: "rook-endgames"),
        Row(fact: .outpost, lesson: "outposts"),
        Row(fact: .isolatedPawn, lesson: "outposts"),
        Row(fact: .doubledPawn, lesson: "outposts"),
        Row(fact: .bishopPair, lesson: "what-now"),
        Row(lesson: "what-now"),
    ]

    @Test(arguments: rows) func theLessonForWhatAReadingFound(_ row: Row) {
        let id = LessonLink.id(played: nil, moves: .either, deed: row.deed, fact: row.fact, in: row.position)
        #expect(id == row.lesson && Course.lessons.contains { $0.id == id })
    }

    @Test func aPawnMoveWherePiecesWereRightComesFirst() {
        #expect(LessonLink.id(played: .pawns, moves: .pieces, deed: .gainsSpace, fact: .idle, in: Self.quiet) == "pawns-stay")
        #expect(LessonLink.id(played: .pieces, moves: .pawns, deed: .gainsSpace, fact: nil, in: Self.quiet) == "space")
    }

    @Test func nothingIsOfferedInTactics() {
        #expect(LessonLink.id(for: Reading(.start, lines: [], inOpeningList: true)) == nil)
        #expect(LessonLink.id(for: Reading(Self.quiet, lines: [])) != nil)
    }

    @Test func learnStandsAfterPuzzles() {
        #expect(AppSection.main == [.play, .puzzles, .learn, .games, .progress])
    }

    @Test func progressIsKeptBesideTheOtherSettings() async throws {
        let folder = URL.temporaryDirectory.appending(path: "lessons-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let database = try await GameDatabase.open(in: folder, keptDeviceID: nil, hasKeychain: false), store = DatabaseLessons(database: database)
        try await store.set("test", solved: 2)
        try await database.set("pace", .string("slow"))
        let solved = try await store.solved(["test", "other"])
        let pace = try await database.setting("pace")
        #expect(solved == ["test": 2] && pace == .string("slow"))
    }
}
