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
