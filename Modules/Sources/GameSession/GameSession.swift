import ChessCore
import Observation

/// Runs one game against the computer: turns, clocks, takebacks, pace, saving and the result.
@MainActor
@Observable
public final class GameSession {
    public enum DrawOffer: Sendable { case none, asked, refused }

    public let id: String
    public let human: Side
    public private(set) var state: GameState
    public private(set) var isThinking = false
    /// The opponent gave no legal move. `askAgain` tries once more.
    public private(set) var opponentFailed = false
    /// The last change couldn't be saved, for example because the device is full. The game goes on.
    public private(set) var isUnsaved = false
    /// Your draw offer. A refusal stays until the next change.
    public private(set) var drawOffer = DrawOffer.none
    /// For each hint, the number of events in the log when it was shown.
    public private(set) var aids: [Int]

    /// How long the computer waits. A change counts from its next move on.
    @ObservationIgnored public var pace: Pace
    /// Whether the computer may give up a lost game (D-036).
    @ObservationIgnored public var opponentMayResign = false
    /// Told after every change: a move, a takeback, the end, or the clocks stopping or going on.
    @ObservationIgnored public var onChange: (() -> Void)?

    @ObservationIgnored private let opponent: any Opponent
    @ObservationIgnored private let store: any GameStore
    @ObservationIgnored private let timer: any GameTimer
    @ObservationIgnored private var thinking: Task<Void, Never>?
    @ObservationIgnored private var flag: Task<Void, Never>?
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var asking: Task<Void, Never>?
    /// How many half-moves the game had at the last refusal. It isn't stored.
    private var refusedAt: Int?

    /// The game stands still until `enter`.
    public init(id: String, state: GameState, human: Side, pace: Pace, aids: [Int] = [], opponent: any Opponent, store: any GameStore,
                timer: any GameTimer = SystemTimer()) {
        self.id = id
        self.state = state
        self.human = human
        self.pace = pace
        self.aids = aids
        self.opponent = opponent
        self.store = store
        self.timer = timer
    }

    isolated deinit {
        thinking?.cancel()
        flag?.cancel()
        asking?.cancel()
    }

    /// Both clocks right now, or nil without a clock.
    public var clocks: Clocks? { state.clocks(at: timer.now) }

    public var isYourTurn: Bool { state.game.outcome == nil && state.game.position.sideToMove == human }

    public var canTakeBack: Bool { state.game.outcome == nil && !state.isPaused && state.game.moves.count >= takebackCount }

    /// The game is on screen.
    public func enter() {
        guard state.isPaused else { return }
        state.resume(at: timer.now)
        watchClock()
        think()
        onChange?()
    }

    /// The game is no longer on screen: the clocks stop, and nothing goes on in the background.
    public func leave() {
        guard !state.isPaused else { return }
        state.pause(at: timer.now)
        changed()
    }

    /// Returns once everything so far has been handed to the store.
    public func finishSaving() async { await saving?.value }

    public func play(_ move: Move) throws(GameState.EventError) {
        guard state.game.outcome != nil || isYourTurn else { throw .notYourTurn }
        let events = state.log.count
        defer { if state.log.count != events { changed() } }
        try state.play(move, at: timer.now)
    }

    /// Takes back your last move, and the reply if there was one.
    public func takeBack() {
        guard canTakeBack else { return }
        state.takeBack(takebackCount, at: timer.now)
        changed()
    }

    public func resign() {
        guard state.game.outcome == nil else { return }
        state.resign(human, at: timer.now)
        changed()
    }

    /// On your turn, and after a refusal again five moves later.
    public var canOfferDraw: Bool {
        isYourTurn && !state.isPaused && !state.game.moves.isEmpty && drawOffer != .asked
            && refusedAt.map { state.game.moves.count >= $0 + 10 } ?? true
    }

    public func offerDraw() {
        guard canOfferDraw else { return }
        drawOffer = .asked
        asking = Task { [opponent, game = state.game, weak self] in
            // If it can't judge the position, it plays on.
            let accepts = (try? await opponent.acceptsDraw(in: game)) ?? false
            // Any change in the meantime cancels this task and withdraws the offer.
            guard !Task.isCancelled, let self else { return }
            if accepts {
                state.agreeDraw(at: timer.now)
                changed()
            } else {
                refusedAt = state.game.moves.count
                drawOffer = .refused
            }
        }
    }

    /// Notes that a hint was shown, so that the game no longer counts towards your strength. Once for a position.
    public func noteHint() {
        guard state.game.outcome == nil, aids.last != state.log.count else { return }
        aids.append(state.log.count)
        save()
    }

    public func askAgain() {
        guard opponentFailed else { return }
        think()
    }

    private var takebackCount: Int { isYourTurn ? 2 : 1 }

    private func changed() {
        asking?.cancel()
        drawOffer = .none
        save()
        watchClock()
        think()
        onChange?()
    }

    /// Saves one after the other, so an older state never replaces a newer one.
    private func save() {
        // A game without a move isn't kept.
        guard state.log.contains(where: { if case .move = $0 { true } else { false } }) else { return }
        let snapshot = GameSnapshot(id: id, log: state.logText, left: state.left, now: clocks, aids: aids)
        saving = Task { [previous = saving, store, weak self] in
            await previous?.value
            do {
                try await store.save(snapshot)
                self?.isUnsaved = false
            } catch {
                self?.isUnsaved = true
            }
        }
    }

    private func watchClock() {
        flag?.cancel()
        flag = nil
        guard let deadline = state.deadline else { return }
        flag = Task { [timer, weak self] in
            try? await timer.sleep(until: deadline)
            guard !Task.isCancelled, let self, state.expire(at: timer.now) else { return }
            changed()
        }
    }

    /// Drops any earlier request, and asks for a reply if it's the computer's turn.
    private func think() {
        thinking?.cancel()
        thinking = nil
        isThinking = false
        opponentFailed = false
        guard state.game.outcome == nil, !state.isPaused, !isYourTurn else { return }
        isThinking = true
        let asked = timer.now
        let request = ReplyRequest(id: id, log: state.logText, game: state.game, remaining: clocks?[human.opposite])
        thinking = Task { [saving, opponent, timer, pace, opponentMayResign, weak self] in
            // Your move is safe before anyone answers it.
            await saving?.value
            guard !Task.isCancelled else { return }
            if opponentMayResign, (try? await opponent.resigns(in: request.game)) == true {
                try? await timer.sleep(until: asked + pace.wait(likeliest: 1, remaining: request.remaining))
                if !Task.isCancelled { self?.giveUp() }
                return
            }
            let reply = try? await opponent.reply(to: request)
            if let reply {
                try? await timer.sleep(until: asked + pace.wait(likeliest: reply.likeliest, remaining: request.remaining))
            }
            // A takeback, a break or the end cancels this task, so a late reply never counts.
            guard !Task.isCancelled else { return }
            self?.receive(reply)
        }
    }

    private func giveUp() {
        state.resign(human.opposite, at: timer.now)
        changed()
    }

    private func receive(_ reply: Reply?) {
        let events = state.log.count
        if let reply { try? state.play(reply.move, at: timer.now) }
        if state.log.count != events {
            changed()
        } else {
            isThinking = false
            opponentFailed = true
        }
    }
}
