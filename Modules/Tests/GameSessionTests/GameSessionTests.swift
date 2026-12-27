import ChessCore
import Foundation
import GameSession
import Synchronization
import Testing

/// Time that only moves when the test says so.
final class TestTimer: GameTimer {
    private struct Sleeper { let until: Duration; let wake: CheckedContinuation<Void, any Error> }
    private struct Inner { var now = Duration.zero; var sleepers: [UUID: Sleeper] = [:]; var cancelled: Set<UUID> = [] }
    private let inner = Mutex(Inner())

    var now: Duration { inner.withLock { $0.now } }

    func sleep(until: Duration) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (wake: CheckedContinuation<Void, any Error>) in
                enum Next { case wait, wake, cancel }
                let next: Next = inner.withLock {
                    if $0.cancelled.remove(id) != nil { return .cancel }
                    if until <= $0.now { return .wake }
                    $0.sleepers[id] = Sleeper(until: until, wake: wake)
                    return .wait
                }
                switch next {
                case .wait: break
                case .wake: wake.resume()
                case .cancel: wake.resume(throwing: CancellationError())
                }
            }
        } onCancel: {
            let sleeper = inner.withLock { inner -> Sleeper? in
                if let sleeper = inner.sleepers.removeValue(forKey: id) { return sleeper }
                inner.cancelled.insert(id)
                return nil
            }
            sleeper?.wake.resume(throwing: CancellationError())
        }
    }

    func advance(_ milliseconds: Int) {
        let due = inner.withLock { inner in
            inner.now += .milliseconds(milliseconds)
            let due = inner.sleepers.filter { $0.value.until <= inner.now }
            due.keys.forEach { inner.sleepers[$0] = nil }
            return due.values.sorted { $0.until < $1.until }
        }
        due.forEach { $0.wake.resume() }
    }
}

struct Broken: Error {}

@MainActor final class Script: Opponent, GameStore {
    var replies: [Reply] = []
    var requests: [ReplyRequest] = []
    var saved: [GameSnapshot] = []
    var order: [String] = []
    var full = false
    var held: [CheckedContinuation<Void, Never>] = []
    var holds = false
    var accepts = false
    var gives = false

    func acceptsDraw(in game: Game) async throws -> Bool {
        order.append("offer")
        if holds { await withCheckedContinuation { held.append($0) } }
        return accepts
    }

    func resigns(in game: Game) async throws -> Bool {
        order.append("resign?")
        return gives
    }

    func reply(to request: ReplyRequest) async throws -> Reply {
        requests.append(request)
        order.append("ask")
        let reply = replies.isEmpty ? nil : replies.removeFirst()
        if holds { await withCheckedContinuation { held.append($0) } }
        guard let reply else { throw Broken() }
        return reply
    }

    func save(_ snapshot: GameSnapshot) async throws {
        order.append("save")
        if full { throw Broken() }
        saved.append(snapshot)
    }
}

@MainActor @Suite struct GameSessionTests {
    let timer = TestTimer(), script = Script()

    func session(_ control: String? = "600+0", human: Side = .white, pace: Pace = .instant, replies: [(String, Double)] = []) -> GameSession {
        script.replies = replies.map { Reply(move: Move(uci: $0.0)!, likeliest: $0.1) }
        let session = GameSession(id: "g", state: GameState(control: control.flatMap { TimeControl($0) }), human: human, pace: pace,
                                  opponent: script, store: script, timer: timer)
        session.enter()
        return session
    }

    /// Lets everything that is ready run.
    func settle() async { for _ in 0..<200 { await Task.yield() } }

    @Test func theComputerAnswersAfterTheMoveIsSaved() async throws {
        let session = session(replies: [("e7e5", 1)])
        try session.play(Move(uci: "e2e4")!)
        #expect(session.isThinking)
        await settle()
        #expect(session.state.logText == "e2e4 e7e5")
        #expect(!session.isThinking)
        #expect(script.order == ["save", "ask", "save"])
        #expect(script.saved.map(\.log) == ["e2e4", "e2e4 e7e5"])
        #expect(script.requests.first?.log == "e2e4")
    }

    @Test func theComputerBeginsWhenItHasWhite() async {
        let session = session(human: .black, replies: [("d2d4", 1)])
        await settle()
        #expect(session.state.logText == "d2d4")
    }

    @Test func youCannotMoveForTheComputer() async {
        let session = session(human: .black, pace: .natural, replies: [("d2d4", 1)])
        #expect(throws: GameState.EventError.notYourTurn) { try session.play(Move(uci: "e2e4")!) }
    }

    @Test func theNaturalPaceWaitsAndRunsOnItsClock() async throws {
        let session = session(pace: .natural, replies: [("e7e5", 0.5)])
        try session.play(Move(uci: "e2e4")!)
        await settle()
        timer.advance(2849); await settle()
        #expect(session.state.logText == "e2e4")
        timer.advance(1); await settle()
        #expect(session.state.logText == "e2e4 e7e5")
        #expect(session.state.left == [600_000, 597_150])
    }

    @Test func theSearchCountsTowardsTheWait() async throws {
        script.holds = true
        let session = session(pace: .natural, replies: [("e7e5", 1)])
        try session.play(Move(uci: "e2e4")!)
        await settle()
        timer.advance(2000)
        script.held.removeFirst().resume(); await settle()
        #expect(session.state.logText == "e2e4 e7e5")
        #expect(session.state.left.last == 598_000)
    }

    @Test func aLateReplyToATakenBackMoveIsDropped() async throws {
        script.holds = true
        let session = session(replies: [("e7e5", 1), ("d7d5", 1)])
        try session.play(Move(uci: "e2e4")!)
        await settle()
        #expect(session.canTakeBack)
        session.takeBack()
        #expect(session.state.logText == "e2e4 <1")
        #expect(!session.isThinking)
        try session.play(Move(uci: "d2d4")!)
        await settle()
        script.held.removeFirst().resume(); await settle()
        #expect(session.state.logText == "e2e4 <1 d2d4")
        script.held.removeFirst().resume(); await settle()
        #expect(session.state.logText == "e2e4 <1 d2d4 d7d5")
    }

    @Test func aTakebackOnYourTurnTakesBothMoves() async throws {
        let session = session(replies: [("e7e5", 1)])
        #expect(!session.canTakeBack)
        try session.play(Move(uci: "e2e4")!); await settle()
        session.takeBack()
        #expect(session.state.logText == "e2e4 e7e5 <2")
        await settle()
        #expect(script.saved.last?.log == "e2e4 e7e5 <2")
    }

    @Test func theComputersFirstMoveCannotBeTakenBack() async {
        let session = session(human: .black, replies: [("d2d4", 1)])
        await settle()
        #expect(!session.canTakeBack)
        session.takeBack()
        #expect(session.state.logText == "d2d4")
    }

    @Test func leavingStopsEverythingAndComingBackAsksAgain() async throws {
        let session = session(pace: .natural, replies: [("e7e5", 1), ("c7c5", 1)])
        try session.play(Move(uci: "e2e4")!)
        await settle()
        timer.advance(300)
        session.leave()
        #expect(!session.isThinking)
        await session.finishSaving()
        #expect(script.saved.last?.now == Clocks(white: 600_000, black: 599_700))
        timer.advance(5_000_000); await settle()
        #expect(session.state.logText == "e2e4")
        session.enter(); await settle()
        timer.advance(700); await settle()
        #expect(session.state.logText == "e2e4 c7c5")
        #expect(session.state.left.last == 599_000)
    }

    @Test func yourTimeRunsOutByItself() async throws {
        let session = session("60+0", replies: [("e7e5", 1)])
        try session.play(Move(uci: "e2e4")!); await settle()
        timer.advance(59_999); await settle()
        #expect(session.state.game.outcome == nil)
        timer.advance(1); await settle()
        #expect(session.state.logText == "e2e4 e7e5 0-1:time")
        #expect(script.saved.last?.log == "e2e4 e7e5 0-1:time")
        #expect(script.saved.last?.now == Clocks(white: 0, black: 60_000))
    }

    @Test func resigningEndsTheGameWhileTheComputerThinks() async throws {
        script.holds = true
        let session = session(replies: [("e7e5", 1)])
        try session.play(Move(uci: "e2e4")!); await settle()
        session.resign()
        script.held.removeFirst().resume(); await settle()
        #expect(session.state.logText == "e2e4 0-1:resignation")
        #expect(!session.isThinking)
    }

    @Test func aGameWithoutAMoveIsNeverSaved() async {
        let session = session()
        session.leave(); session.enter(); session.resign()
        await session.finishSaving()
        #expect(script.saved.isEmpty)
    }

    @Test func aFullDeviceDoesNotStopTheGame() async throws {
        script.full = true
        let session = session(replies: [("e7e5", 1), ("b8c6", 1)])
        try session.play(Move(uci: "e2e4")!); await settle()
        #expect(session.state.logText == "e2e4 e7e5")
        #expect(session.isUnsaved)
        script.full = false
        try session.play(Move(uci: "g1f3")!); await settle()
        #expect(!session.isUnsaved)
        #expect(script.saved.last?.log == "e2e4 e7e5 g1f3 b8c6")
    }

    @Test(arguments: [nil, "e7e2"]) func aFailedReplyCanBeAskedForAgain(first: String?) async throws {
        let session = session(replies: [])
        if let first { script.replies = [Reply(move: Move(uci: first)!, likeliest: 1)] }
        try session.play(Move(uci: "e2e4")!); await settle()
        #expect(session.opponentFailed)
        #expect(!session.isThinking)
        script.replies = [Reply(move: Move(uci: "e7e5")!, likeliest: 1)]
        session.askAgain(); await settle()
        #expect(!session.opponentFailed)
        #expect(session.state.logText == "e2e4 e7e5")
    }
}

/// Draw offers, the computer's resigning, and hints.
@MainActor @Suite struct OfferTests {
    let timer = TestTimer(), script = Script()

    func session(_ log: String, aids: [Int] = []) throws -> GameSession {
        let state = try GameState(control: TimeControl("600+0"), log: log, left: log.split(separator: " ").map { _ in 600_000 }, now: nil)
        let session = GameSession(id: "g", state: state, human: .white, pace: .instant, aids: aids, opponent: script, store: script, timer: timer)
        session.enter()
        return session
    }

    func settle() async { for _ in 0..<200 { await Task.yield() } }

    @Test func anAcceptedOfferIsADraw() async throws {
        script.accepts = true
        let session = try session("e2e4 e7e5")
        session.offerDraw()
        #expect(session.drawOffer == .asked)
        await settle()
        #expect(session.state.logText == "e2e4 e7e5 1/2-1/2:agreement")
        #expect(script.saved.last?.log == "e2e4 e7e5 1/2-1/2:agreement")
        #expect(session.clocks == Clocks(white: 600_000, black: 600_000))
        #expect(session.drawOffer == .none)
    }

    @Test func afterARefusalYouWaitFiveMoves() async throws {
        let session = try session("e2e4 e7e5")
        #expect(session.canOfferDraw)
        session.offerDraw(); await settle()
        #expect(session.drawOffer == .refused)
        #expect(session.state.game.outcome == nil)
        #expect(!session.canOfferDraw)
        for (move, reply) in [("g1f3", "b8c6"), ("f1c4", "g8f6"), ("d2d3", "f8c5"), ("c2c3", "d7d6")] {
            script.replies = [Reply(move: Move(uci: reply)!, likeliest: 1)]
            try session.play(Move(uci: move)!); await settle()
            #expect(session.drawOffer == .none)
            #expect(!session.canOfferDraw)
        }
        session.offerDraw(); await settle()
        #expect(script.order.filter { $0 == "offer" }.count == 1)
        script.replies = [Reply(move: Move(uci: "a7a6")!, likeliest: 1)]
        try session.play(Move(uci: "b2b4")!); await settle()
        #expect(session.canOfferDraw)
    }

    @Test func offersAreMadeOnYourTurnInAGameThatHasBegun() async throws {
        let session = try session("")
        #expect(!session.canOfferDraw)
        script.holds = true
        try session.play(Move(uci: "e2e4")!); await settle()
        #expect(!session.canOfferDraw) // the computer is thinking
        session.offerDraw()
        #expect(session.drawOffer == .none)
        script.held.removeFirst().resume()
    }

    /// An answer that comes after your next move no longer counts.
    @Test func movingOnWithdrawsTheOffer() async throws {
        script.accepts = true
        script.holds = true
        let session = try session("e2e4 e7e5")
        session.offerDraw(); await settle()
        try session.play(Move(uci: "g1f3")!)
        script.held.removeFirst().resume(); await settle()
        #expect(session.state.logText == "e2e4 e7e5 g1f3")
        #expect(session.drawOffer == .none)
        for held in script.held { held.resume() }
    }

    @Test func theComputerResignsOnlyIfItMay() async throws {
        script.gives = true
        script.replies = [Reply(move: Move(uci: "b8c6")!, likeliest: 1)]
        let session = try session("e2e4 e7e5")
        try session.play(Move(uci: "g1f3")!); await settle()
        #expect(session.state.logText == "e2e4 e7e5 g1f3 b8c6")
        session.opponentMayResign = true
        try session.play(Move(uci: "f1c4")!); await settle()
        #expect(session.state.logText == "e2e4 e7e5 g1f3 b8c6 f1c4 1-0:resignation")
        #expect(!session.isThinking)
        #expect(script.order.filter { $0 == "resign?" }.count == 1)
    }

    @Test func aHintIsNotedOnceForEachPosition() async throws {
        let session = try session("e2e4 e7e5", aids: [1])
        session.noteHint()
        session.noteHint()
        #expect(session.aids == [1, 2])
        await session.finishSaving()
        #expect(script.saved.last?.aids == [1, 2])
        #expect(script.saved.count == 1)
    }
}

@Suite struct PaceTests {
    @Test func followsItsRule() {
        #expect(Pace.instant.wait(likeliest: 0.1, remaining: nil) == .zero)
        #expect(Pace.natural.wait(likeliest: 1, remaining: nil) == ms(700))
        #expect(Pace.natural.wait(likeliest: 0, remaining: nil) == ms(5000))
        #expect(Pace.natural.wait(likeliest: 0.5, remaining: 600_000) == ms(2850))
        #expect(Pace.natural.wait(likeliest: 0.5, remaining: 60_000) == ms(1500))
        #expect(Pace.natural.wait(likeliest: 0.5, remaining: 4_000) == ms(100))
    }
}

@MainActor @Suite struct ChangeTests {
    let timer = TestTimer(), script = Script()

    /// A screen that only listens sees every state of the game.
    @Test func everyChangeIsTold() async throws {
        script.replies = [Reply(move: Move(uci: "e7e5")!, likeliest: 1)]
        let session = GameSession(id: "g", state: GameState(control: TimeControl("600+0")), human: .white, pace: .instant,
                                  opponent: script, store: script, timer: timer)
        var told: [String] = []
        session.onChange = { [unowned session] in told.append(session.state.logText + (session.state.isPaused ? " paused" : "")) }
        session.enter()
        try session.play(Move(uci: "e2e4")!)
        for _ in 0..<200 { await Task.yield() }
        session.takeBack()
        session.leave()
        session.enter()
        session.resign()
        #expect(told == ["", "e2e4", "e2e4 e7e5", "e2e4 e7e5 <2", "e2e4 e7e5 <2 paused", "e2e4 e7e5 <2", "e2e4 e7e5 <2 0-1:resignation"])
    }
}
