import ChessCore
import Foundation

public enum LinkRole: Sendable, Hashable {
    case host, guest
    public var other: LinkRole { self == .host ? .guest : .host }
}

/// What a device keeps about two-device play besides the games (data reference, section 11, rule 11).
public struct LinkMemory: Sendable, Equatable, Codable {
    /// The game open between the two devices, and the invitation it came from.
    public var open: String?
    public var invitation: Int?
    /// The latest game with the other device.
    public var latest: String?
    /// Invitations taken back, and invitations whose game was left.
    public var withdrawn: Set<Int> = []
    public var left: Set<Int> = []

    public init() {}
}

public struct LinkInvitation: Sendable, Equatable {
    public let number: Int
    public let what: LinkMessage.Invite

    /// The inviter's side, for a new game.
    public var side: Side? { if case .new(let side, _, _) = what { side } else { nil } }
    public var control: TimeControl? { if case .new(_, let clock, _) = what { clock.flatMap { TimeControl($0) } } else { nil } }
    /// The unfinished game it offers to go on with.
    public var resumes: String? { if case .existing(let record) = what { LinkGame(record: record)?.id } else { nil } }
}

/// What the person at this device does.
public enum LinkAction: Sendable, Equatable {
    case invite(side: Side, control: TimeControl?, start: Position?)
    case resume(id: String)
    case withdraw, accept, decline
    case move(Move)
    case resign, offerDraw, acceptDraw, declineDraw, finishLater
}

/// What has to happen, in this order: an event is saved before it's sent.
public enum LinkEffect: Sendable, Equatable {
    case save(LinkGame)
    /// The game has no move after all, so it isn't kept.
    case discard(id: String)
    case remember(LinkMemory)
    case send(LinkMessage)
    /// The connection counts as lost.
    case close(String)
}

/// One device's side of two-device play, as a plain value. It's told what happens and when, on a steady timer,
/// and answers with what to do. The host keeps the official game. The same inputs give the same answers.
public struct LinkMachine: Sendable {
    public static let pingEvery = Duration.seconds(2)
    public static let silence = Duration.seconds(6)

    public let role: LinkRole
    public let device: String
    public let play: LinkGame.Play
    private let version: LinkVersion
    private let begun: @Sendable () -> String
    private var random: LinkRandom

    public private(set) var memory: LinkMemory
    /// Every game with the other device this one knows.
    public private(set) var games: [String: LinkGame]

    // What the current connection has brought. All of it goes when the connection does.
    public private(set) var connection = 0
    private var isLinked = false
    private var agreed = false
    /// Both have the same game, or the host's version of it: the board may open.
    public private(set) var isReady = false
    private var heard = Duration.zero
    private var greeted = Duration.zero
    private var nextPing = Duration.zero
    private var mismatches = 0
    /// The guest has sent `mine` a second time on this connection.
    private var offeredBack = false
    public private(set) var incoming: LinkInvitation?
    public private(set) var outgoing: LinkInvitation?
    private var myOffer: Int?
    private var theirOffer: Int?
    /// The guest has accepted a draw and waits for the host to record it.
    private var awaitingDraw = false
    /// Whose app is too old to play with the other.
    public private(set) var updateNeeded: LinkRole?

    /// The guest's events the host hasn't confirmed: each one's place, and its player's clock before it.
    private var unconfirmed: [(index: Int, clock: Int)] = []
    /// Since when the clock of this device's player runs, and since when the other one is shown running.
    private(set) var runningSince: Duration?
    private var theirsSince: Duration?

    public init(role: LinkRole, device: String, play: LinkGame.Play = .devices, memory: LinkMemory = LinkMemory(), games: [LinkGame] = [],
                version: LinkVersion = .current, seed: UInt64 = .random(in: .min ... .max), begun: @escaping @Sendable () -> String) {
        self.role = role
        self.device = device
        self.play = play
        self.version = version
        self.begun = begun
        random = LinkRandom(state: seed)
        self.games = Dictionary(games.filter { $0.play == play }.map { ($0.id, $0) }) { $1 }
        self.memory = memory
        // A game without a move isn't kept, so a restart may find the open one gone.
        if let open = memory.open, self.games[open]?.isOver != false { self.memory.open = nil }
        if let latest = memory.latest, self.games[latest] == nil { self.memory.latest = nil }
    }

    // MARK: What can be seen

    /// The open game, or else the latest one.
    public var current: LinkGame? { (memory.open ?? memory.latest).flatMap { games[$0] } }
    private var open: LinkGame? { memory.open.flatMap { games[$0] } }

    /// The side of this device's player in `game`.
    public func side(in game: LinkGame) -> Side { role == .host ? game.hostSide : game.hostSide.opposite }

    /// The board is open and the game goes on.
    public var isLive: Bool { isReady && open != nil && open?.isOver == false }
    public var isMyTurn: Bool { isLive && !awaitingDraw && open.map { $0.turn == side(in: $0) } == true }
    public var drawOffered: Bool { theirOffer != nil }
    public var drawPending: Bool { myOffer != nil }
    /// A clock of the open game is running.
    public var isClockRunning: Bool { runningSince != nil || theirsSince != nil }

    /// Both clocks of the current game at that moment. This device measures its own player's time. The other
    /// one runs down on screen only: its own device says what's left.
    public func clocks(at time: Duration) -> Clocks? {
        guard let game = current, game.control != nil else { return nil }
        var clocks = game.clocks
        let own = side(in: game)
        if let runningSince { clocks[own] = max(0, clocks[own] - Self.milliseconds(time - runningSince)) }
        if let theirsSince { clocks[own.opposite] = max(0, clocks[own.opposite] - Self.milliseconds(time - theirsSince)) }
        return clocks
    }

    /// When `tick` has something to do next.
    public var nextWake: Duration? {
        guard isLinked else { return nil }
        var times = [nextPing, heard + Self.silence + .milliseconds(1)]
        if role == .guest, agreed, !isReady { times.append(greeted + Self.silence + .milliseconds(1)) }
        if let runningSince, let open { times.append(runningSince + .milliseconds(open.clocks[side(in: open)])) }
        return times.min()
    }

    /// A game of the other device's, if it's of the kind played here.
    private func read(_ record: Data) -> LinkGame? {
        LinkGame(record: record).flatMap { $0.play == play ? $0 : nil }
    }

    /// A game that came from the other side, as this one keeps it.
    private func own(_ game: LinkGame) -> LinkGame {
        guard play == .friend else { return game }
        var game = game
        game.mark(you: side(in: game))
        return game
    }

    /// What of a game goes to the other side. A friend never gets your notes.
    private func shared(_ game: LinkGame) -> Data { play == .friend ? game.official : game.record }

    /// Makes a game known that a message is about, from this device's store.
    public mutating func know(_ game: LinkGame) {
        if game.play == play, games[game.id] == nil { games[game.id] = game }
    }

    // MARK: The connection

    /// A new connection to a trusted device. Its number goes with each of its messages.
    public mutating func connect(at time: Duration) -> [LinkEffect] {
        var effects = disconnect(at: time)
        connection += 1
        isLinked = true
        heard = time
        nextPing = time + Self.pingEvery
        effects.append(.send(.hello(link: version.link, lowest: version.lowest, device: device)))
        return effects
    }

    /// The connection is gone: a running clock stops and is saved, the board closes, and open offers and
    /// invitations lapse.
    public mutating func disconnect(at time: Duration) -> [LinkEffect] {
        var effects: [LinkEffect] = []
        if runningSince != nil, let id = memory.open {
            stopClock(at: time)
            save(id, &effects)
        }
        theirsSince = nil
        isLinked = false
        agreed = false
        isReady = false
        mismatches = 0
        offeredBack = false
        incoming = nil
        outgoing = nil
        myOffer = nil
        theirOffer = nil
        awaitingDraw = false
        unconfirmed = []
        return effects
    }

    public mutating func tick(at time: Duration) -> [LinkEffect] {
        var effects: [LinkEffect] = []
        expire(at: time, &effects)
        guard isLinked else { return effects }
        if time - heard > Self.silence { return effects + lose("silent", at: time) }
        if role == .guest, agreed, !isReady, time - greeted > Self.silence { return effects + lose("no game", at: time) }
        if time >= nextPing {
            effects.append(.send(.ping(id: open?.id, n: open?.log.count ?? 0)))
            nextPing = time + Self.pingEvery
        }
        return effects
    }

    private mutating func lose(_ why: String, at time: Duration) -> [LinkEffect] {
        disconnect(at: time) + [.close(why)]
    }

    // MARK: Messages

    public mutating func receive(_ message: LinkMessage, on number: Int, at time: Duration) -> [LinkEffect] {
        guard isLinked, number == connection else { return [] }
        heard = time
        var effects: [LinkEffect] = []
        switch message {
        case .hello(let link, let lowest, _):
            greet(LinkVersion(link: link, lowest: lowest), at: time, &effects)
            return effects
        case .refuse(let updateMe):
            updateNeeded = updateMe ? role.other : role
            return effects
        default:
            break
        }
        guard agreed else { return effects }
        switch message {
        case .mine(let record):
            guard role == .host else { break }
            let theirs = record.flatMap { read($0) }
            if !isReady || theirs.map(hasNews) == true { compare(theirs, at: time, &effects) }
        case .game(let record, let open, let inv):
            guard role == .guest else { break }
            let game = record.flatMap { read($0) }
            if record != nil, game == nil { return effects + lose("unreadable game", at: time) }
            adopt(game, open: open, invitation: inv, at: time, &effects)
        case .leave(let id):
            left(id, at: time, &effects)
        case .ping(let id, let n):
            guard isReady, let game = open, id == game.id else { break }
            mismatches = n == game.log.count ? 0 : mismatches + 1
            if mismatches >= 3 { return effects + lose("different lengths", at: time) }
        default:
            guard isReady else { break }
            play(message, at: time, &effects)
        }
        return effects
    }

    /// Everything that needs the board to be open on both sides.
    private mutating func play(_ message: LinkMessage, at time: Duration, _ effects: inout [LinkEffect]) {
        switch message {
        case .made(let id, let n, let text, let left):
            if role == .host { made(id, n, text, left, at: time, &effects) }
        case .played(let id, let n, let text, let left):
            if role == .guest { played(id, n, text, left, at: time, &effects) }
        case .invite(let inv, let what):
            if open == nil { incoming = LinkInvitation(number: inv, what: what) }
        case .withdraw(let inv):
            if incoming?.number == inv { incoming = nil }
        case .declineInvitation(let inv):
            if outgoing?.number == inv { outgoing = nil }
        case .accept(let inv, let record):
            // Only the host opens games. A yes to an invitation that no longer stands is ignored.
            if role == .host, let outgoing, outgoing.number == inv, open == nil {
                begin(outgoing, theirs: record.flatMap { read($0) }, at: time, &effects)
            }
        case .offer(let id, let offer, let n):
            guard let game = open, game.id == id, !game.isOver, n == game.log.count else {
                effects.append(.send(.declineDraw(offer: offer)))
                return
            }
            if role == .host, myOffer != nil { agree(at: time, &effects) } else { theirOffer = offer }
        case .acceptDraw(let offer):
            guard role == .host, let game = open, !game.isOver else { return }
            if myOffer == offer { agree(at: time, &effects) } else { answer(game, &effects) }
        case .declineDraw(let offer):
            if myOffer == offer { myOffer = nil }
            awaitingDraw = false
        default:
            break
        }
    }

    private mutating func greet(_ theirs: LinkVersion, at time: Duration, _ effects: inout [LinkEffect]) {
        switch version.common(with: theirs) {
        case .use:
            agreed = true
            greeted = time
            updateNeeded = nil
            if role == .guest { effects.append(.send(.mine(game: memory.latest.flatMap { games[$0] }.map(shared)))) }
        case .updateMe:
            updateNeeded = role
            effects.append(.send(.refuse(updateMe: true)))
        case .updateOther:
            updateNeeded = role.other
            effects.append(.send(.refuse(updateMe: false)))
        }
    }

    // MARK: After every new connection

    /// Whether the guest's version of a game holds something the host still has to take: more events after its
    /// own, or the guest's resignation.
    private func hasNews(_ theirs: LinkGame) -> Bool {
        guard let mine = games[theirs.id], !mine.isOver else { return false }
        return Self.isAhead(theirs, of: mine) || Self.endsInResignation(theirs, of: mine.hostSide.opposite)
    }

    /// Whether `game` has everything `other` has, and more.
    private static func isAhead(_ game: LinkGame, of other: LinkGame) -> Bool {
        game.log.count > other.log.count && game.log.starts(with: other.log)
    }

    private static func endsInResignation(_ game: LinkGame, of side: Side) -> Bool {
        guard case .end(let outcome)? = game.log.last, outcome.reason == .resignation else { return false }
        return game.maker(of: .end(outcome)) == side
    }

    /// The host compares the two logs, saves the result and answers with the game.
    private mutating func compare(_ theirs: LinkGame?, at time: Duration, _ effects: inout [LinkEffect]) {
        stopClock(at: time, charging: false)
        theirsSince = nil
        if let theirs { settle(theirs, &effects) }
        isReady = true
        // With a friend, one direction can stall while the other goes on, so the guest may have left a game on an
        // old board and be offering it when another has begun. It gets our version of that one first. Your own
        // devices share their games through iCloud too, and what they send each other stays as 1.0 knows it.
        if play == .friend, let theirs, let mine = games[theirs.id], mine.log != theirs.log, mine.id != memory.open, open != nil {
            effects.append(.send(.game(mine.official, open: false, inv: nil)))
        }
        if let game = open {
            effects.append(.send(.game(game.official, open: true, inv: memory.invitation)))
        } else {
            let game = theirs.flatMap { games[$0.id] }
            if let game, memory.latest != game.id {
                memory.latest = game.id
                effects.append(.remember(memory))
            }
            effects.append(.send(.game(game?.official, open: false, inv: nil)))
        }
        startClock(at: time)
    }

    /// Brings the guest's version of a game together with the host's.
    private mutating func settle(_ theirs: LinkGame, _ effects: inout [LinkEffect]) {
        guard var mine = games[theirs.id] else {
            // A game without a move isn't a record.
            guard theirs.hasMoves else { return }
            games[theirs.id] = own(theirs)
            save(theirs.id, &effects)
            return
        }
        guard mine.start == theirs.start, mine.control == theirs.control, mine.hostSide == theirs.hostSide else { return }
        let before = mine
        let phone = mine.hostSide.opposite, count = mine.log.count
        if theirs.log == mine.log {
            mine.clocks[phone] = theirs.clocks[phone]
        } else if theirs.log.starts(with: mine.log) {
            // The guest was ahead, or the host lost its last move in a power cut.
            var longer = mine
            for index in count..<theirs.log.count where index >= longer.log.count {
                guard longer.add(theirs.log[index], left: theirs.left[index]) else { return }
            }
            longer.clocks[phone] = theirs.clocks[phone]
            mine = longer
        } else if !mine.log.starts(with: theirs.log), case .end(let outcome)? = theirs.log.last, outcome.reason == .resignation,
                  mine.maker(of: .end(outcome)) == phone, mine.add(.end(outcome), left: nil) {
            mine.clocks[phone] = theirs.clocks[phone]
        }
        guard mine != before else { return }
        games[mine.id] = mine
        save(mine.id, &effects)
        if mine.isOver { close(mine.id, &effects) }
    }

    /// The guest shows exactly what the host says.
    private mutating func adopt(_ theirs: LinkGame?, open isOpen: Bool, invitation: Int?, at time: Duration,
                                _ effects: inout [LinkEffect]) {
        // The host can lose events to a power cut, also in a game that isn't this device's latest. It gets them
        // back: moves if nothing else has happened since, this player's resignation also after another move.
        if !isReady, !offeredBack, let theirs, let mine = games[theirs.id],
           Self.isAhead(mine, of: theirs) || !theirs.isOver && Self.endsInResignation(mine, of: side(in: mine)) {
            offeredBack = true
            greeted = time
            effects.append(.send(.mine(game: shared(mine))))
            return
        }
        let wasReady = isReady
        isReady = true
        // Old news: the host's answer to something late about a finished game. It's kept, and the game that has
        // begun since stays open, with its clock.
        if wasReady, let theirs, let open = memory.open, theirs.id != open, !isOpen || theirs.isOver {
            let mine = games[theirs.id]
            var game = mine ?? own(theirs)
            game.replace(with: theirs)
            games[game.id] = game
            if game != mine { save(game.id, &effects) }
            return
        }
        awaitingDraw = false
        // Within a connection, the host's game may have been sent before it had this device's latest events, which
        // are still on their way.
        let underWay = wasReady && theirs.map(lacksOnlyUnconfirmed) == true
        if !underWay { unconfirmed = [] }
        // Then, and with a game that holds nothing new, a running clock runs on: none of this turn counts yet.
        let runsOn = isOpen && wasReady && theirs.map {
            !$0.isOver && $0.id == memory.open && (underWay || $0.log == games[$0.id]?.log)
        } == true
        let previous = memory
        if let theirs {
            let mine = games[theirs.id]
            if !runsOn {
                stopClock(at: time, charging: !theirs.isOver && theirs.id == memory.open)
                theirsSince = nil
            }
            var game = own(theirs)
            if underWay, let mine {
                game = mine
            } else if var kept = mine {
                kept.replace(with: theirs)
                // Within a connection, the clock of this device's player is this device's to measure.
                if wasReady, kept.log == mine!.log { kept.clocks[side(in: kept)] = mine!.clocks[side(in: kept)] }
                game = kept
            }
            games[game.id] = game
            if game != mine { save(game.id, &effects) }
            if mine?.hasMoves == true, !game.hasMoves { effects.append(.discard(id: game.id)) }
            memory.latest = game.id
            if isOpen, !game.isOver {
                if let invitation, memory.withdrawn.contains(invitation) || memory.left.contains(invitation) {
                    memory.open = nil
                    effects.append(.send(.leave(id: game.id)))
                    forget(game.id)
                } else {
                    if memory.open != game.id {
                        incoming = nil
                        outgoing = nil
                        myOffer = nil
                        theirOffer = nil
                    }
                    memory.open = game.id
                    memory.invitation = invitation
                }
            } else {
                memory.open = nil
                if game.isOver { clearOffers() } else { forget(game.id) }
            }
        } else if let id = memory.open {
            stopClock(at: time)
            memory.open = nil
            forget(id)
        }
        if memory != previous { effects.append(.remember(memory)) }
        startClock(at: time)
    }

    private func lacksOnlyUnconfirmed(_ theirs: LinkGame) -> Bool {
        guard theirs.id == current?.id, let mine = games[theirs.id], Self.isAhead(mine, of: theirs) else { return false }
        return (theirs.log.count..<mine.log.count).allSatisfy { index in unconfirmed.contains { $0.index == index } }
    }

    // MARK: Moves

    /// The host gets the guest's move, resignation or lost time.
    private mutating func made(_ id: String, _ n: Int, _ text: String, _ left: Int?, at time: Duration, _ effects: inout [LinkEffect]) {
        guard var game = games[id] else { return }
        if game.isOver { return answer(game, &effects) }
        // An earlier event is missing: connect again and compare.
        if n > game.log.count { return effects += lose("gap", at: time) }
        guard let event = GameEvent(text) else { return answer(game, &effects) }
        let phone = game.hostSide.opposite, index = game.log.count
        var allowed = n == index && game.turn == phone
        if case .end(let outcome) = event, outcome.reason == .resignation { allowed = game.maker(of: event) == phone }
        if case .end(let outcome) = event, outcome.reason == .agreement { allowed = false }
        guard allowed, game.add(event, left: left) else { return answer(game, &effects) }
        // The clock running here stops uncounted when the other device ends the game.
        if id == memory.open { stopClock(at: time, charging: false) }
        games[id] = game
        myOffer = nil
        save(id, &effects)
        if index == 0 { recall(id, &effects) }
        effects.append(.send(.played(id: id, n: index, event: text, left: left)))
        if game.isOver { close(id, &effects) }
        theirsSince = nil
        startClock(at: time)
    }

    /// The guest gets an official event.
    private mutating func played(_ id: String, _ n: Int, _ text: String, _ left: Int?, at time: Duration,
                                 _ effects: inout [LinkEffect]) {
        guard var game = games[id], let event = GameEvent(text) else { return }
        let hadMoves = game.hasMoves
        awaitingDraw = false
        var resign: Side?
        if n < game.log.count {
            if game.log[n] == event {
                unconfirmed.removeAll { $0.index <= n }
                return
            }
            // The host's event came first: the guest's own is dropped.
            guard let first = unconfirmed.first(where: { $0.index >= n }) else { return effects += lose("another event", at: time) }
            let dropped = game.log[n...]
            let resigned = dropped.contains { if case .end(let outcome) = $0 { outcome.reason == .resignation } else { false } }
            game.truncate(to: n)
            if resigned { resign = side(in: game) }
            // A dropped move takes its increment with it, also with a resignation after it.
            if case .move? = dropped.first { game.clocks[side(in: game)] = first.clock }
            unconfirmed = []
        } else if n > game.log.count {
            return effects += lose("gap", at: time)
        }
        stopClock(at: time, charging: false)
        theirsSince = nil
        guard game.add(event, left: left) else { return effects += lose("impossible event", at: time) }
        games[id] = game
        // Their move answers our offer.
        myOffer = nil
        save(id, &effects)
        if hadMoves, !game.hasMoves { effects.append(.discard(id: id)) }
        if !hadMoves, game.hasMoves { recall(id, &effects) }
        if game.isOver { close(id, &effects) }
        startClock(at: time)
        // A resignation still holds after the host's move.
        if let resign, !game.isOver {
            make(.end(Outcome(resign == .white ? .black : .white, .resignation)), in: id, at: time, &effects)
        }
    }

    /// The whole official game, for a guest that has something else.
    private func answer(_ game: LinkGame, _ effects: inout [LinkEffect]) {
        let isOpen = memory.open == game.id && !game.isOver
        effects.append(.send(.game(game.official, open: isOpen, inv: isOpen ? memory.invitation : nil)))
    }

    /// An event of this device's player: saved, then sent.
    private mutating func make(_ event: GameEvent, in id: String? = nil, at time: Duration, _ effects: inout [LinkEffect]) {
        guard var game = (id ?? memory.open).flatMap({ games[$0] }), !game.isOver else { return }
        let own = side(in: game), index = game.log.count
        let before = game.clocks[own]
        stopClock(at: time)
        game = games[game.id]!
        var left: Int?
        if game.control != nil {
            left = game.clocks[own]
            // The first move of a game brings no increment.
            if case .move = event, game.hasMoves { left! += game.control!.increment * 1000 }
        }
        guard game.add(event, left: left) else { return startClock(at: time) }
        games[game.id] = game
        theirOffer = nil
        theirsSince = nil
        save(game.id, &effects)
        let text = event.text
        if role == .host {
            effects.append(.send(.played(id: game.id, n: index, event: text, left: left)))
        } else {
            unconfirmed.append((index, before))
            effects.append(.send(.made(id: game.id, n: index, event: text, left: left)))
        }
        if game.isOver { close(game.id, &effects) }
        startClock(at: time)
    }

    private mutating func agree(at time: Duration, _ effects: inout [LinkEffect]) {
        expire(at: time, &effects)
        make(.end(Outcome(.draw, .agreement)), at: time, &effects)
    }

    // MARK: Games opening and closing

    public mutating func perform(_ action: LinkAction, at time: Duration) -> [LinkEffect] {
        var effects: [LinkEffect] = []
        expire(at: time, &effects)
        let mayInvite = isReady && open == nil && updateNeeded == nil
        switch action {
        case .invite(let side, let control, let start):
            if mayInvite { invite(.new(side: side, clock: control?.notation, start: start?.fen), &effects) }
        case .resume(let id):
            if mayInvite, let game = games[id], !game.isOver, game.hasMoves { invite(.existing(game.official), &effects) }
        case .withdraw:
            guard let outgoing else { break }
            self.outgoing = nil
            memory.withdrawn.insert(outgoing.number)
            effects += [.remember(memory), .send(.withdraw(inv: outgoing.number))]
        case .decline:
            guard let incoming else { break }
            self.incoming = nil
            effects.append(.send(.declineInvitation(inv: incoming.number)))
        case .accept:
            guard isReady, open == nil, let incoming else { break }
            var theirs: LinkGame?
            if case .existing(let record) = incoming.what { theirs = read(record) }
            if role == .host {
                begin(incoming, theirs: theirs, at: time, &effects)
            } else {
                self.incoming = nil
                effects.append(.send(.accept(inv: incoming.number, game: theirs.flatMap { games[$0.id] }.map(shared))))
            }
        case .move(let move):
            if isMyTurn { make(.move(move), at: time, &effects) }
        case .resign:
            if isLive, let game = open {
                awaitingDraw = false
                // Nothing is kept of a game without a move. So that this holds also if the news never arrives,
                // the game counts as left, too.
                if !game.hasMoves, let invitation = memory.invitation { memory.left.insert(invitation) }
                make(.end(Outcome(side(in: game) == .white ? .black : .white, .resignation)), at: time, &effects)
            }
        case .offerDraw:
            guard isLive, myOffer == nil, let game = open else { break }
            if theirOffer != nil { return effects + perform(.acceptDraw, at: time) }
            let offer = random.number()
            myOffer = offer
            effects.append(.send(.offer(id: game.id, offer: offer, n: game.log.count)))
        case .acceptDraw:
            guard isLive, let offer = theirOffer else { break }
            theirOffer = nil
            if role == .host {
                agree(at: time, &effects)
            } else {
                awaitingDraw = true
                effects.append(.send(.acceptDraw(offer: offer)))
            }
        case .declineDraw:
            guard let offer = theirOffer else { break }
            theirOffer = nil
            effects.append(.send(.declineDraw(offer: offer)))
        case .finishLater:
            finishLater(at: time, &effects)
        }
        return effects
    }

    private mutating func invite(_ what: LinkMessage.Invite, _ effects: inout [LinkEffect]) {
        let invitation = LinkInvitation(number: random.number(), what: what)
        outgoing = invitation
        effects.append(.send(.invite(inv: invitation.number, to: what)))
    }

    /// The host opens a game: a new one, or one to go on with.
    private mutating func begin(_ invitation: LinkInvitation, theirs: LinkGame?, at time: Duration, _ effects: inout [LinkEffect]) {
        let id: String
        switch invitation.what {
        case .new(let side, let clock, let start):
            // `side` is the inviter's.
            let inviterIsHost = invitation.number == outgoing?.number
            id = random.id()
            guard let game = LinkGame.new(play: play, id: id, begun: begun(), hostSide: inviterIsHost ? side : side.opposite,
                                          clock: clock, start: start), !game.isOver else { return }
            games[id] = own(game)
        case .existing(let record):
            guard let offered = read(record) else { return }
            id = offered.id
            // The guest's version counts for its own player's clock; its yes carries it, or its invitation did.
            if let theirs { settle(theirs, &effects) } else if games[id] == nil { settle(offered, &effects) }
        }
        incoming = nil
        outgoing = nil
        guard let game = games[id] else { return }
        if game.isOver {
            effects.append(.send(.game(game.official, open: false, inv: invitation.number)))
            return
        }
        memory.open = id
        memory.latest = id
        memory.invitation = invitation.number
        clearOffers()
        effects += [.remember(memory), .send(.game(game.official, open: true, inv: invitation.number))]
        startClock(at: time)
    }

    /// Closes the game at once. It waits until one of you invites the other to go on.
    private mutating func finishLater(at time: Duration, _ effects: inout [LinkEffect]) {
        guard let game = open else { return }
        stopClock(at: time)
        theirsSince = nil
        clearOffers()
        memory.open = nil
        if let invitation = memory.invitation { memory.left.insert(invitation) }
        if game.hasMoves { save(game.id, &effects) } else { forget(game.id) }
        effects.append(.remember(memory))
        if isLinked { effects.append(.send(.leave(id: game.id))) }
    }

    /// The other device has finished later.
    private mutating func left(_ id: String, at time: Duration, _ effects: inout [LinkEffect]) {
        guard memory.open == id else { return }
        stopClock(at: time)
        theirsSince = nil
        clearOffers()
        memory.open = nil
        if games[id]?.hasMoves == true { save(id, &effects) } else { forget(id) }
        effects.append(.remember(memory))
    }

    /// A finished game is no longer open. It stays the latest one.
    private mutating func close(_ id: String, _ effects: inout [LinkEffect]) {
        guard memory.open == id else { return }
        runningSince = nil
        theirsSince = nil
        memory.open = nil
        memory.latest = id
        clearOffers()
        effects.append(.remember(memory))
    }

    private mutating func clearOffers() {
        myOffer = nil
        theirOffer = nil
        awaitingDraw = false
    }

    /// A game without a move is thrown away: it's never stored, and it's no longer the latest. It's remembered
    /// until the app closes, because a first move may still be on its way.
    private mutating func forget(_ id: String) {
        guard games[id]?.hasMoves == false else { return }
        if memory.latest == id { memory.latest = nil }
    }

    /// The first move of a game that was thrown away arrived after all, so it's the latest game again.
    private mutating func recall(_ id: String, _ effects: inout [LinkEffect]) {
        guard memory.open == nil, memory.latest != id else { return }
        memory.latest = id
        effects.append(.remember(memory))
    }

    private func save(_ id: String, _ effects: inout [LinkEffect]) {
        if let game = games[id], game.hasMoves { effects.append(.save(game)) }
    }

    // MARK: Clocks

    /// Only this device calls time for its player.
    private mutating func expire(at time: Duration, _ effects: inout [LinkEffect]) {
        guard let runningSince, let game = open,
              time - runningSince >= .milliseconds(game.clocks[side(in: game)]) else { return }
        var after = game.game
        after.flag(game.turn)
        make(.end(after.outcome!), at: time, &effects)
    }

    /// The clock runs from the moment the other side's move is on screen. White's first move is free.
    private mutating func startClock(at time: Duration) {
        guard isLive, let game = open, game.control != nil, game.hasMoves else { return }
        if game.turn == side(in: game) {
            theirsSince = nil
            runningSince = runningSince ?? time
        } else {
            runningSince = nil
            theirsSince = theirsSince ?? time
        }
    }

    /// Takes the time used off this device's player, unless the other device ended the game.
    private mutating func stopClock(at time: Duration, charging: Bool = true) {
        defer { runningSince = nil }
        guard charging, let runningSince, let id = memory.open, var game = games[id] else { return }
        let own = side(in: game)
        game.clocks[own] = max(0, game.clocks[own] - Self.milliseconds(time - runningSince))
        games[id] = game
    }

    private static func milliseconds(_ duration: Duration) -> Int { Int(duration / .milliseconds(1)) }
}

/// The random numbers of a machine: invitations, offers and record IDs. A seed makes a test repeatable.
struct LinkRandom: Sendable {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }

    /// Small enough to be a whole number in any JSON reader.
    mutating func number() -> Int { Int(next() >> 16) + 1 }

    mutating func id() -> String { String(format: "%016llx%016llx", next(), next()) }
}
