import ChessCore

/// Milliseconds left for each side.
public struct Clocks: Sendable, Hashable {
    public var white: Int
    public var black: Int

    public init(white: Int, black: Int) {
        self.white = white
        self.black = black
    }

    public subscript(side: Side) -> Int {
        get { side == .white ? white : black }
        set { if side == .white { white = newValue } else { black = newValue } }
    }
}

/// Everything about one game. It changes only through its events, and the same events at the same times always
/// give the same game. Times are read off a steady timer that the caller chooses.
public struct GameState: Sendable, Equatable {
    public enum EventError: Error, Equatable { case illegal, over, paused, notYourTurn }
    public enum RestoreError: Error, Equatable { case event(Int), count, clocks }

    public let start: Position
    public let control: TimeControl?
    /// The current line: what remains once takebacks are applied.
    public private(set) var game: Game
    /// Everything that happened, takebacks included. Nothing is ever taken out.
    public private(set) var log: [GameEvent] = []
    /// For each event, the milliseconds left for the side that made it. Nil for takebacks, the end, and without a clock.
    public private(set) var left: [Int?] = []
    public private(set) var isPaused = true

    /// Both clocks when the running one was last started or stopped.
    private var banked: Clocks
    private var runningSince: Duration?
    /// Both clocks after each move of the current line, beginning with the full time.
    private var history: [Clocks]

    /// A new game. It stands still until `resume`.
    public init(start: Position = .start, control: TimeControl?) {
        self.start = start
        self.control = control
        game = Game(start: start)
        let full = (control?.base ?? 0) * 1000
        banked = Clocks(white: full, black: full)
        history = [banked]
    }

    /// A saved game. It stands still until `resume`.
    public init(start: Position = .start, control: TimeControl?, log text: String, left: [Int?], now: Clocks?) throws(RestoreError) {
        self.init(start: start, control: control)
        let words = text.split(separator: " ")
        guard words.count == left.count else { throw .count }
        for (index, word) in words.enumerated() {
            guard let event = GameEvent(word), log.last?.isEnd != true else { throw .event(index) }
            if case .move = event {
                guard (left[index] != nil) == (control != nil), left[index] ?? 0 >= 0 else { throw .clocks }
            } else if left[index] != nil {
                throw .clocks
            }
            switch event {
            case .move(let move):
                let side = game.position.sideToMove
                guard (try? game.play(move)) != nil else { throw .event(index) }
                if let time = left[index] { banked[side] = time }
                history.append(banked)
            case .takeback(let count):
                guard game.outcome == nil, count <= game.moves.count else { throw .event(index) }
                shorten(by: count)
            case .end(let outcome):
                // What the rules decide has to be true on the board.
                guard game.outcome != nil || !Self.decidedByRules.contains(outcome.reason) else { throw .event(index) }
                game.end(outcome)
                guard game.outcome == outcome else { throw .event(index) }
            }
            log.append(event)
        }
        self.left = left
        if control != nil, let now {
            guard now.white >= 0, now.black >= 0 else { throw .clocks }
            banked = now
        }
    }

    public var logText: String { log.map(\.text).joined(separator: " ") }

    /// Both clocks at that moment, or nil without a clock.
    public func clocks(at time: Duration) -> Clocks? {
        guard control != nil else { return nil }
        var clocks = banked
        if let runningSince {
            let side = game.position.sideToMove
            clocks[side] = max(0, clocks[side] - Self.milliseconds(time - runningSince))
        }
        return clocks
    }

    /// When the running clock reaches zero, or nil if none is running.
    public var deadline: Duration? {
        runningSince.map { $0 + .milliseconds(banked[game.position.sideToMove]) }
    }

    /// The first move of a game is free: it uses no time and brings no increment.
    public mutating func play(_ move: Move, at time: Duration) throws(EventError) {
        expire(at: time)
        guard game.outcome == nil else { throw .over }
        guard !isPaused else { throw .paused }
        let side = game.position.sideToMove, isFirst = game.moves.isEmpty
        do { try game.play(move) } catch { throw .illegal }
        // `clocks` would now charge the other side, so the time used is worked out here.
        if let runningSince { banked[side] -= Self.milliseconds(time - runningSince) }
        if let control, !isFirst { banked[side] += control.increment * 1000 }
        history.append(banked)
        append(.move(move), left: control == nil ? nil : banked[side])
        if let outcome = game.outcome { append(.end(outcome)) }
        run(from: time)
    }

    /// Takes back half-moves, and puts both clocks back to where they were.
    public mutating func takeBack(_ count: Int, at time: Duration) {
        expire(at: time)
        guard game.outcome == nil, (1...2).contains(count), count <= game.moves.count else { return }
        shorten(by: count)
        append(.takeback(count))
        run(from: time)
    }

    public mutating func resign(_ side: Side, at time: Duration) {
        expire(at: time)
        guard game.outcome == nil else { return }
        stop(at: time)
        game.resign(side)
        append(.end(game.outcome!))
    }

    public mutating func agreeDraw(at time: Duration) {
        expire(at: time)
        guard game.outcome == nil else { return }
        stop(at: time)
        game.agreeDraw()
        append(.end(game.outcome!))
    }

    /// Ends the game if the running clock has reached zero. Says whether it did.
    @discardableResult
    public mutating func expire(at time: Duration) -> Bool {
        guard game.outcome == nil, let deadline, time >= deadline else { return false }
        stop(at: time)
        game.flag(game.position.sideToMove)
        append(.end(game.outcome!))
        return true
    }

    public mutating func pause(at time: Duration) {
        expire(at: time)
        stop(at: time)
        isPaused = true
    }

    public mutating func resume(at time: Duration) {
        guard isPaused else { return }
        isPaused = false
        run(from: time)
    }

    private mutating func append(_ event: GameEvent, left time: Int? = nil) {
        log.append(event)
        left.append(time)
    }

    private mutating func stop(at time: Duration) {
        if let clocks = clocks(at: time) { banked = clocks }
        runningSince = nil
    }

    private mutating func run(from time: Duration) {
        let runs = control != nil && !isPaused && game.outcome == nil && !game.moves.isEmpty
        runningSince = runs ? time : nil
    }

    /// Plays the shorter line again, so that repetitions and captured pieces are right too.
    private mutating func shorten(by count: Int) {
        var shorter = Game(start: start)
        for move in game.moves.dropLast(count) { try! shorter.play(move) }
        game = shorter
        history.removeLast(count)
        banked = history.last!
    }

    private static let decidedByRules: Set<EndReason> = [.checkmate, .stalemate, .repetition, .fifty, .material]

    private static func milliseconds(_ duration: Duration) -> Int { Int(duration / .milliseconds(1)) }
}

extension GameEvent {
    var isEnd: Bool { if case .end = self { true } else { false } }
}
