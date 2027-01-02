import ChessCore
import Foundation
import Testing
@testable import GameSession

@Suite struct LinkConnectingTests {
    @Test func theyGreetAndCompare() {
        var pair = LinkPair()
        pair.connect()
        #expect(pair.host.isReady && pair.guest.isReady)
        #expect(pair.sent.count == 4) // two hellos, mine, game
        #expect(pair.host.current == nil && !pair.host.isLive)
    }

    @Test func nothingBoardRelatedBeforeTheComparison() {
        var pair = LinkPair()
        pair.connect(deliver: false)
        pair.act(.host, .invite(side: .white, control: nil, start: nil), deliver: false)
        #expect(pair.host.outgoing == nil)
    }

    @Test(arguments: [(2, 2, LinkRole.guest), (1, 1, .host)])
    func versionsThatDoNotFitSayWhichAppToUpdate(host: Int, lowest: Int, expected: LinkRole) {
        // A newer Mac that no longer speaks version 1, or an iPhone that doesn't.
        var pair = host == 2 ? LinkPair(hostVersion: LinkVersion(link: 2, lowest: 2)) : LinkPair(guestVersion: LinkVersion(link: 2, lowest: 2))
        pair.connect()
        #expect(pair.host.updateNeeded == expected && pair.guest.updateNeeded == expected)
        #expect(!pair.host.isReady && !pair.guest.isReady)
        pair.act(.host, .invite(side: .white, control: nil, start: nil))
        #expect(pair.guest.incoming == nil)
        // It stays quiet and doesn't give up the connection over and over.
        pair.wait(7)
        pair.take(pair.guest.receive(.ping(id: nil, n: 0), on: pair.guest.connection, at: pair.time), from: .guest)
        pair.take(pair.guest.tick(at: pair.time), from: .guest)
        #expect(pair.closed[.guest] == [])
    }

    @Test func aNewerAppThatStillSpeaksOursPlays() {
        var pair = LinkPair(guestVersion: LinkVersion(link: 9, lowest: 1))
        pair.connect()
        #expect(pair.host.isReady && pair.guest.isReady && pair.host.updateNeeded == nil)
    }

    @Test func silenceEndsTheConnectionAndSoDoesAMissingAnswer() {
        var pair = LinkPair.playing()
        pair.wait(6.1)
        pair.take(pair.host.tick(at: pair.time), from: .host)
        #expect(pair.closed[.host] == ["silent"] && !pair.host.isReady)

        var waiting = LinkPair()
        waiting.connect(deliver: false)
        waiting.deliver(to: .guest) // the Mac's hello; its answer never comes
        waiting.wait(5.9)
        waiting.take(waiting.guest.receive(.ping(id: nil, n: 0), on: waiting.guest.connection, at: waiting.time), from: .guest)
        waiting.wait(0.2)
        waiting.take(waiting.guest.tick(at: waiting.time), from: .guest)
        #expect(waiting.closed[.guest] == ["no game"])
    }

    @Test func aPingEveryTwoSecondsAndThreeDifferentLengthsEndTheConnection() {
        var pair = LinkPair.playing()
        pair.sent = []
        pair.wait(2)
        pair.take(pair.host.tick(at: pair.time), from: .host)
        #expect(pair.sent.map(\.message) == [.ping(id: pair.host.current!.id, n: 0)])
        for _ in 1...3 {
            #expect(pair.closed[.host] == [])
            pair.take(pair.host.receive(.ping(id: pair.host.current!.id, n: 4), on: pair.host.connection, at: pair.time), from: .host)
        }
        #expect(pair.closed[.host] == ["different lengths"])
    }

    @Test func messagesOfAnEarlierConnectionAreIgnored() {
        var pair = LinkPair.playing()
        pair.play("e2e4", deliver: false)
        let late = pair.wire
        pair.disconnect()
        pair.connect()
        let before = pair.guest.current
        pair.wire = late
        pair.deliver()
        #expect(pair.guest.current == before)
    }
}

@Suite struct LinkInvitationTests {
    @Test(arguments: [LinkRole.host, .guest]) func eitherDeviceInvites(inviter: LinkRole) {
        var pair = LinkPair()
        pair.connect()
        pair.act(inviter, .invite(side: .black, control: TimeControl("180+2"), start: nil))
        #expect(pair[inviter].outgoing != nil && pair[inviter.other].incoming?.side == .black)
        pair.act(inviter.other, .accept)
        #expect(pair.host.isLive && pair.guest.isLive && pair.agrees)
        #expect(pair.host.current?.control == TimeControl("180+2"))
        #expect(pair.host.current?.hostSide == (inviter == .host ? .black : .white))
        #expect(pair.saved[.host]!.isEmpty && pair.saved[.guest]!.isEmpty) // no move yet
        #expect(pair.host.outgoing == nil && pair.guest.incoming == nil)
    }

    @Test func declinedAndWithdrawn() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.host, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .decline)
        #expect(pair.host.outgoing == nil && pair.guest.incoming == nil && !pair.host.isLive)
        pair.act(.guest, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .withdraw)
        #expect(pair.host.incoming == nil)
        pair.act(.host, .accept)
        #expect(!pair.host.isLive)
    }

    @Test func aGameBegunAsItWasWithdrawnIsLeft() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.guest, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .withdraw, deliver: false)
        pair.act(.host, .accept)
        #expect(!pair.host.isLive && !pair.guest.isLive)
        #expect(pair.guest.memory.open == nil && pair.host.memory.open == nil)
    }

    @Test func theFirstAcceptedCounts() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.host, .invite(side: .white, control: nil, start: nil), deliver: false)
        pair.act(.guest, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .accept, deliver: false)
        pair.act(.host, .accept, deliver: false)
        let first = pair.host.current!.id
        pair.deliver()
        #expect(pair.host.current?.id == first && pair.guest.current?.id == first && pair.host.isLive && pair.guest.isLive)
    }

    @Test func invitationsLapseWithTheConnection() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.host, .invite(side: .white, control: nil, start: nil))
        pair.disconnect()
        #expect(pair.host.outgoing == nil && pair.guest.incoming == nil)
    }
}

@Suite struct LinkPlayingTests {
    @Test func movesAndEachDevicesOwnClock() {
        var pair = LinkPair.playing()
        pair.wait(30)
        pair.play("e2e4") // the first move is free
        pair.wait(5)
        pair.play("e7e5")
        pair.wait(7)
        pair.play("g1f3")
        #expect(pair.agrees)
        #expect(pair.host.current?.left == [600_000, 597_000, 595_000])
        #expect(pair.saved[.guest]!.count == 1 && pair.saved[.host]!.count == 1)
        pair.wait(3)
        #expect(pair.guest.clocks(at: pair.time) == Clocks(white: 595_000, black: 594_000))
    }

    /// A slow connection costs nobody time: each device measures from the moment the move is on its screen.
    @Test func theWayOverTheAirCostsNothing() {
        var pair = LinkPair.playing()
        pair.play("e2e4", deliver: false)
        pair.wait(4)
        pair.deliver()
        pair.wait(1)
        pair.play("e7e5")
        #expect(pair.host.current?.clocks == Clocks(white: 600_000, black: 601_000))
    }

    @Test func savedBeforeSentAndTheMacAnswers() {
        var pair = LinkPair.playing(host: .black)
        let effects = pair.guest.perform(.move(Move(uci: "e2e4")!), at: pair.time)
        guard case .save = effects.first else { Issue.record("not saved first"); return }
        pair.take(effects, from: .guest)
        let answer = LinkMessage(pair.wire[0].data)!
        pair.wire = []
        let answered = pair.host.receive(answer, on: pair.host.connection, at: pair.time)
        guard case .save = answered.first, case .send(.played(_, 0, "e2e4", 600_000)) = answered.last else {
            Issue.record("\(answered)")
            return
        }
    }

    @Test func checkmateEndsItOnBoth() {
        var pair = LinkPair.playing()
        for move in ["f2f3", "e7e5", "g2g4", "d8h4"] { pair.play(move) }
        #expect(pair.agrees && pair.host.current?.game.outcome == Outcome(.black, .checkmate))
        #expect(!pair.host.isLive && pair.host.memory.open == nil && pair.guest.memory.open == nil)
        #expect(pair.sent.allSatisfy { if case .made(_, _, let event, _) = $0.message { !event.contains(":") } else { true } })
    }

    @Test(arguments: [LinkRole.host, .guest]) func resigning(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(9)
        pair.act(who, .resign)
        #expect(pair.agrees && pair.host.current?.game.outcome?.reason == .resignation)
        // The device that ends it counts its own player's time. A clock running on the other one stops uncounted.
        #expect(pair.host.current?.clocks == Clocks(white: 600_000, black: who == .guest ? 591_000 : 600_000))
    }

    @Test(arguments: [LinkRole.host, .guest]) func onlyTheOwnDeviceCallsTime(loser: LinkRole) {
        var pair = LinkPair.playing(host: loser == .host ? .black : .white, clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.take(pair[loser.other].receive(.ping(id: nil, n: 0), on: pair[loser.other].connection, at: pair.time), from: loser.other)
        pair.take(pair[loser.other].tick(at: pair.time), from: loser.other)
        #expect(pair.host.current?.isOver == false)
        pair.take(pair[loser].receive(.ping(id: nil, n: 0), on: pair[loser].connection, at: pair.time), from: loser)
        pair.take(pair[loser].tick(at: pair.time), from: loser)
        pair.deliver()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 1-0:time")
    }

    @Test func aMoveAfterTheTimeIsGoneIsNotPlayed() {
        var pair = LinkPair.playing(clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.act(.guest, .move(Move(uci: "e7e5")!))
        #expect(pair.host.current?.logText == "e2e4 1-0:time")
    }

    @Test func drawOffers() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.host, .offerDraw)
        #expect(pair.guest.drawOffered)
        pair.play("e7e5") // the move answers it
        #expect(!pair.guest.drawOffered && !pair.host.drawPending)
        pair.act(.guest, .offerDraw)
        pair.act(.host, .declineDraw)
        #expect(!pair.guest.drawPending && !pair.host.drawOffered)
        pair.act(.guest, .offerDraw)
        pair.act(.host, .acceptDraw)
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 e7e5 1/2-1/2:agreement")
    }

    @Test(arguments: [LinkRole.host, .guest]) func offeredByOneAcceptedByTheOther(accepter: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(accepter.other, .offerDraw)
        pair.act(accepter, .acceptDraw)
        #expect(pair.agrees && pair.host.current?.game.outcome == Outcome(.draw, .agreement))
    }

    @Test func bothOfferingIsADraw() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.host, .offerDraw, deliver: false)
        pair.act(.guest, .offerDraw)
        #expect(pair.agrees && pair.host.current?.game.outcome == Outcome(.draw, .agreement))
    }

    @Test func anOfferThatArrivesLateDoesNotCount() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.host, .offerDraw, deliver: false)
        pair.play("e7e5", deliver: false)
        pair.deliver()
        #expect(!pair.guest.drawOffered && !pair.host.drawPending && pair.host.current?.isOver == false)
    }

    @Test func theMacsEventCameFirst() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.guest, .move(Move(uci: "e7e5")!), deliver: false)
        pair.act(.host, .resign, deliver: false)
        pair.deliver()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 0-1:resignation")
    }

    @Test func aResignationCrossingTheMacsMoveIsSentAgain() {
        var pair = LinkPair.playing(host: .black)
        pair.play("e2e4")
        pair.play("e7e5")
        pair.act(.guest, .move(Move(uci: "g1f3")!))
        pair.act(.host, .move(Move(uci: "b8c6")!), deliver: false)
        pair.act(.guest, .resign, deliver: false)
        pair.deliver()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 e7e5 g1f3 b8c6 0-1:resignation")
    }
}

@Suite struct LinkRecoveryTests {
    /// The iPhone's move is confirmed while its resignation, made after it, is still on the way.
    @Test func aConfirmedMoveLeavesTheResignationAfterItUnconfirmed() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.guest, .move(Move(uci: "e7e5")!), deliver: false)
        pair.deliver(to: .host)
        pair.act(.host, .move(Move(uci: "g1f3")!), deliver: false)
        pair.act(.guest, .resign, deliver: false)
        pair.deliver()
        #expect(pair.closed[.guest] == [] && pair.agrees)
        #expect(pair.host.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
    }
    /// The resignation crossed the Mac's move and was lost on the way, so only the second sending can save it.
    @Test func aResignationLostAfterCrossingIsStillKept() {
        var pair = LinkPair.playing(host: .white)
        pair.play("e2e4")
        pair.act(.host, .offerDraw)
        pair.play("e7e5")
        pair.act(.host, .move(Move(uci: "g1f3")!), deliver: false)
        pair.act(.guest, .resign, deliver: false)
        pair.wire.removeAll { $0.to == .host } // the resignation
        pair.deliver(to: .guest)
        #expect(pair.saved[.guest]!.values.compactMap(LinkGame.init(record:)).first?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
    }

    @Test func aVoidedMoveOfAGameThatEndsWithoutOneIsNotKept() {
        var pair = LinkPair.playing(host: .black)
        pair.act(.guest, .move(Move(uci: "b1a3")!), deliver: false)
        pair.act(.host, .resign, deliver: false)
        pair.deliver()
        #expect(pair.saved[.guest]!.isEmpty && pair.saved[.host]!.isEmpty)
        #expect(pair.guest.current?.game.moves.isEmpty == true && pair.agrees)
    }

    /// The Mac lost a move to a power cut, and the iPhone's latest game is by then another one.
    @Test func anOlderGameTheMacForgotAMoveOfIsRepairedWhenItOpens() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        let before = (games: pair.saved[.host]!, memory: pair.memory[.host]!)
        pair.play("e7e5")
        let id = pair.host.current!.id
        pair.act(.host, .finishLater)
        pair.act(.host, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .accept)
        pair.disconnect()
        pair.host = LinkMachine(role: .host, device: "macdevic", memory: before.memory,
                               games: before.games.values.compactMap(LinkGame.init(record:)), seed: 5, begun: { "" })
        pair.connect()
        #expect(pair.host.isLive && pair.guest.isLive && pair.agrees)
        #expect(pair.host.current?.id == id && pair.host.current?.logText == "e2e4 e7e5")
    }
    /// A Mac that forgot the iPhone's resignation in a power cut, and opens that game again. The iPhone, whose
    /// latest game is another one by then, is about to offer its own version back.
    private func forgottenResignation() -> LinkPair {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        let before = (games: pair.saved[.host]!, memory: pair.memory[.host]!)
        pair.act(.guest, .resign)
        pair.act(.host, .invite(side: .white, control: nil, start: nil))
        pair.act(.guest, .accept)
        pair.disconnect()
        pair.host = LinkMachine(role: .host, device: "macdevic", memory: before.memory,
                               games: before.games.values.compactMap(LinkGame.init(record:)), seed: 5, begun: { "" })
        pair.connect(deliver: false)
        pair.deliver(to: .guest) // the Mac's hello
        pair.deliver(to: .host) // the iPhone's hello and its latest game
        pair.deliver(to: .guest) // the Mac's game, which lacks the resignation
        return pair
    }

    @Test func aResignationTheMacForgotEndsTheGameAlsoAfterItsNextMove() {
        var pair = forgottenResignation()
        pair.act(.host, .move(Move(uci: "g1f3")!), deliver: false)
        pair.deliver()
        #expect(pair.host.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        #expect(pair.agrees && !pair.host.isLive && !pair.guest.isLive && pair.closed[.guest] == [])
    }

    @Test func aResignationTheMacForgotIsOfferedAgainAtTheNextConnection() {
        var pair = forgottenResignation()
        pair.act(.host, .move(Move(uci: "g1f3")!), deliver: false)
        pair.disconnect() // the offer and the news of the move are lost
        pair.connect()
        #expect(pair.host.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        #expect(pair.agrees && !pair.host.isLive && !pair.guest.isLive)
    }

    @Test func aRepeatedGameDoesNotDropAMoveStillOnTheWay() {
        var pair = LinkPair.playing(host: .black)
        pair.act(.guest, .move(Move(uci: "e2e4")!), deliver: false)
        pair.again(from: .host) { if case .game = $0 { true } else { false } }
        #expect(pair.guest.current?.logText == "e2e4" && pair.saved[.guest]!.count == 1 && !pair.guest.isMyTurn)
        pair.deliver()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4" && pair.closed[.guest] == [])
    }

    /// The Mac answers a move it has had already with the whole game, while the iPhone's clock runs.
    @Test func aRepeatedGameDoesNotGiveTimeBack() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        pair.play("g1f3")
        pair.wait(5)
        pair.again(from: .guest) { if case .made = $0 { true } else { false } }
        pair.deliver()
        pair.wait(5)
        pair.play("b8c6")
        #expect(pair.guest.current?.clocks.black == 594_000 && pair.agrees) // 602 less 10, and 2 added
    }

    /// Rule 9: the clock running on the other device stops, and the time since the last move isn't counted.
    @Test func aRepeatedGameDoesNotCommitPartOfATurn() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        pair.play("g1f3")
        pair.wait(5)
        pair.again(from: .guest) { if case .made = $0 { true } else { false } }
        pair.deliver()
        pair.wait(5)
        pair.act(.host, .resign)
        #expect(pair.guest.current?.clocks.black == 602_000 && pair.agrees)
    }

    /// Nothing is kept of a game without a move, so the device that resigned may not even have it after a restart.
    @Test(arguments: [LinkRole.host, .guest]) func resigningBeforeTheFirstMoveHoldsWhenTheNewsIsLost(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.act(who, .resign, deliver: false)
        pair.disconnect()
        pair[who] = LinkMachine(role: who, device: who == .host ? "macdevic" : "phonedev", memory: pair.memory[who]!,
                                seed: 5, begun: { "" })
        pair.connect()
        #expect(!pair.host.isLive && !pair.guest.isLive && pair.host.memory.open == nil && pair.guest.memory.open == nil)
        #expect(pair.saved[.host]!.isEmpty && pair.saved[.guest]!.isEmpty)
    }

    @Test func aLostConnectionStopsTheClockAndTheGameReopens() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(10)
        pair.disconnect()
        #expect(!pair.host.isLive && !pair.guest.isLive)
        pair.wait(100)
        #expect(pair.guest.clocks(at: pair.time)?.black == 590_000)
        pair.connect()
        #expect(pair.host.isLive && pair.guest.isLive && pair.agrees)
        #expect(pair.host.current?.clocks.black == 590_000)
        pair.wait(2)
        pair.play("e7e5")
        #expect(pair.host.current?.clocks.black == 590_000 && pair.agrees) // 588 and 2 added
    }

    @Test func theiPhoneWasAheadByItsMove() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(4)
        pair.act(.guest, .move(Move(uci: "e7e5")!), deliver: false)
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 e7e5" && pair.host.current?.clocks.black == 598_000)
    }

    @Test func aMacThatLostItsLastMoveGetsItBackWithItsClock() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        let before = pair.saved[.host]!
        pair.wait(10)
        pair.play("g1f3")
        pair.disconnect()
        pair.host = LinkMachine(role: .host, device: "macdevic", memory: pair.memory[.host]!, games: before.values.compactMap(LinkGame.init(record:)),
                               seed: 3, begun: { "" })
        pair.connect()
        #expect(pair.agrees && pair.host.current?.logText == "e2e4 e7e5 g1f3" && pair.host.current?.clocks.white == 592_000)
    }

    @Test func aRestartedDeviceFindsItsGameAgain() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.disconnect()
        pair.guest = LinkMachine(role: .guest, device: "phonedev", memory: pair.memory[.guest]!,
                                 games: pair.saved[.guest]!.values.compactMap(LinkGame.init(record:)), seed: 4, begun: { "" })
        pair.connect()
        #expect(pair.guest.isLive && pair.agrees)
    }

    @Test(arguments: [LinkRole.host, .guest]) func finishLaterAndGoingOn(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(3)
        let id = pair.host.current!.id
        pair.act(who, .finishLater)
        #expect(!pair.host.isLive && !pair.guest.isLive)
        pair.disconnect()
        pair.connect()
        #expect(!pair.host.isLive && !pair.guest.isLive) // never back into a game that was left
        pair.act(who.other, .resume(id: id))
        #expect(pair[who].incoming?.resumes == id)
        pair.act(who, .accept)
        #expect(pair.host.isLive && pair.guest.isLive && pair.agrees && pair.host.current?.id == id)
        #expect(pair.host.current?.clocks.black == 597_000)
    }

    @Test(arguments: [LinkRole.host, .guest]) func finishLaterWhileApart(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.disconnect()
        pair.act(who, .finishLater)
        pair.connect()
        #expect(!pair.host.isLive && !pair.guest.isLive && pair.host.memory.open == nil && pair.guest.memory.open == nil)
    }

    /// The first move was on its way as the other device finished later and threw the empty game away.
    @Test(arguments: [LinkRole.host, .guest]) func aFirstMoveCrossingFinishLaterIsKept(mover: LinkRole) {
        var pair = LinkPair.playing(host: mover == .host ? .white : .black)
        pair.act(mover.other, .finishLater, deliver: false)
        pair.act(mover, .move(Move(uci: "a2a4")!), deliver: false)
        pair.deliver()
        #expect(pair.saved[.host]!.count == 1 && pair.saved[.guest]!.count == 1)
        #expect(pair.agrees && pair.host.current?.logText == "a2a4" && !pair.host.isLive && !pair.guest.isLive)
    }

    @Test func aGameWithoutAMoveIsThrownAway() {
        var pair = LinkPair.playing()
        pair.act(.host, .finishLater)
        #expect(pair.host.current == nil && pair.guest.current == nil && pair.saved[.host]!.isEmpty)
    }

    @Test func aGameFinishedOnOneDeviceIsFinishedOnBoth() {
        var pair = LinkPair.playing(clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.act(.guest, .move(Move(uci: "e7e5")!), deliver: false) // calls time; the news never arrives
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.host.current?.isOver == true && !pair.host.isLive && !pair.guest.isLive)
    }

    /// The host answers a late message about a finished game with that game. It mustn't close the one that has
    /// begun since.
    @Test func lateNewsOfAnOldGameLeavesTheOpenOneAlone() throws {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.guest, .resign)
        pair.act(.guest, .invite(side: .white, control: TimeControl("300+2"), start: nil))
        pair.act(.host, .accept)
        pair.play("d2d4")
        let open = try #require(pair.guest.current?.id)
        pair.again(from: .guest) { if case .made(_, _, let event, _) = $0 { event == "1-0:resignation" } else { false } }
        pair.deliver()
        #expect(pair.guest.memory.open == open && pair.guest.memory.latest == open)
        #expect(pair.guest.current?.id == open && pair.guest.isClockRunning == pair.host.isClockRunning)
        pair.play("d7d5")
        #expect(pair.agrees)
    }

    /// A move the host never took is dropped with its increment, also when the guest resigned after it.
    @Test func aDroppedMoveTakesItsIncrementWithIt() throws {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(3)
        pair.act(.guest, .move(Move(uci: "e7e5")!), deliver: false)
        pair.act(.guest, .resign, deliver: false)
        pair.wire = []
        pair.act(.host, .resign, deliver: false)
        pair.deliver(to: .guest)
        #expect(pair.guest.current?.logText == pair.host.current?.logText)
        #expect(pair.guest.current?.clocks == pair.host.current?.clocks)
    }
}
