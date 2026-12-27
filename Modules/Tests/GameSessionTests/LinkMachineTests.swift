import ChessCore
import Foundation
import Testing
@testable import GameSession

@Suite struct LinkConnectingTests {
    @Test func theyGreetAndCompare() {
        var pair = LinkPair()
        pair.connect()
        #expect(pair.mac.isReady && pair.phone.isReady)
        #expect(pair.sent.count == 4) // two hellos, mine, game
        #expect(pair.mac.current == nil && !pair.mac.isLive)
    }

    @Test func nothingBoardRelatedBeforeTheComparison() {
        var pair = LinkPair()
        pair.connect(deliver: false)
        pair.act(.mac, .invite(side: .white, control: nil, start: nil), deliver: false)
        #expect(pair.mac.outgoing == nil)
    }

    @Test(arguments: [(2, 2, LinkRole.iphone), (1, 1, .mac)])
    func versionsThatDoNotFitSayWhichAppToUpdate(mac: Int, lowest: Int, expected: LinkRole) {
        // A newer Mac that no longer speaks version 1, or an iPhone that doesn't.
        var pair = mac == 2 ? LinkPair(macVersion: LinkVersion(link: 2, lowest: 2)) : LinkPair(phoneVersion: LinkVersion(link: 2, lowest: 2))
        pair.connect()
        #expect(pair.mac.updateNeeded == expected && pair.phone.updateNeeded == expected)
        #expect(!pair.mac.isReady && !pair.phone.isReady)
        pair.act(.mac, .invite(side: .white, control: nil, start: nil))
        #expect(pair.phone.incoming == nil)
        // It stays quiet and doesn't give up the connection over and over.
        pair.wait(7)
        pair.take(pair.phone.receive(.ping(id: nil, n: 0), on: pair.phone.connection, at: pair.time), from: .iphone)
        pair.take(pair.phone.tick(at: pair.time), from: .iphone)
        #expect(pair.closed[.iphone] == [])
    }

    @Test func aNewerAppThatStillSpeaksOursPlays() {
        var pair = LinkPair(phoneVersion: LinkVersion(link: 9, lowest: 1))
        pair.connect()
        #expect(pair.mac.isReady && pair.phone.isReady && pair.mac.updateNeeded == nil)
    }

    @Test func silenceEndsTheConnectionAndSoDoesAMissingAnswer() {
        var pair = LinkPair.playing()
        pair.wait(6.1)
        pair.take(pair.mac.tick(at: pair.time), from: .mac)
        #expect(pair.closed[.mac] == ["silent"] && !pair.mac.isReady)

        var waiting = LinkPair()
        waiting.connect(deliver: false)
        waiting.deliver(to: .iphone) // the Mac's hello; its answer never comes
        waiting.wait(5.9)
        waiting.take(waiting.phone.receive(.ping(id: nil, n: 0), on: waiting.phone.connection, at: waiting.time), from: .iphone)
        waiting.wait(0.2)
        waiting.take(waiting.phone.tick(at: waiting.time), from: .iphone)
        #expect(waiting.closed[.iphone] == ["no game"])
    }

    @Test func aPingEveryTwoSecondsAndThreeDifferentLengthsEndTheConnection() {
        var pair = LinkPair.playing()
        pair.sent = []
        pair.wait(2)
        pair.take(pair.mac.tick(at: pair.time), from: .mac)
        #expect(pair.sent.map(\.message) == [.ping(id: pair.mac.current!.id, n: 0)])
        for _ in 1...3 {
            #expect(pair.closed[.mac] == [])
            pair.take(pair.mac.receive(.ping(id: pair.mac.current!.id, n: 4), on: pair.mac.connection, at: pair.time), from: .mac)
        }
        #expect(pair.closed[.mac] == ["different lengths"])
    }

    @Test func messagesOfAnEarlierConnectionAreIgnored() {
        var pair = LinkPair.playing()
        pair.play("e2e4", deliver: false)
        let late = pair.wire
        pair.disconnect()
        pair.connect()
        let before = pair.phone.current
        pair.wire = late
        pair.deliver()
        #expect(pair.phone.current == before)
    }
}

@Suite struct LinkInvitationTests {
    @Test(arguments: [LinkRole.mac, .iphone]) func eitherDeviceInvites(inviter: LinkRole) {
        var pair = LinkPair()
        pair.connect()
        pair.act(inviter, .invite(side: .black, control: TimeControl("180+2"), start: nil))
        #expect(pair[inviter].outgoing != nil && pair[inviter.other].incoming?.side == .black)
        pair.act(inviter.other, .accept)
        #expect(pair.mac.isLive && pair.phone.isLive && pair.agrees)
        #expect(pair.mac.current?.control == TimeControl("180+2"))
        #expect(pair.mac.current?.macSide == (inviter == .mac ? .black : .white))
        #expect(pair.saved[.mac]!.isEmpty && pair.saved[.iphone]!.isEmpty) // no move yet
        #expect(pair.mac.outgoing == nil && pair.phone.incoming == nil)
    }

    @Test func declinedAndWithdrawn() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.mac, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .decline)
        #expect(pair.mac.outgoing == nil && pair.phone.incoming == nil && !pair.mac.isLive)
        pair.act(.iphone, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .withdraw)
        #expect(pair.mac.incoming == nil)
        pair.act(.mac, .accept)
        #expect(!pair.mac.isLive)
    }

    @Test func aGameBegunAsItWasWithdrawnIsLeft() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.iphone, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .withdraw, deliver: false)
        pair.act(.mac, .accept)
        #expect(!pair.mac.isLive && !pair.phone.isLive)
        #expect(pair.phone.memory.open == nil && pair.mac.memory.open == nil)
    }

    @Test func theFirstAcceptedCounts() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.mac, .invite(side: .white, control: nil, start: nil), deliver: false)
        pair.act(.iphone, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .accept, deliver: false)
        pair.act(.mac, .accept, deliver: false)
        let first = pair.mac.current!.id
        pair.deliver()
        #expect(pair.mac.current?.id == first && pair.phone.current?.id == first && pair.mac.isLive && pair.phone.isLive)
    }

    @Test func invitationsLapseWithTheConnection() {
        var pair = LinkPair()
        pair.connect()
        pair.act(.mac, .invite(side: .white, control: nil, start: nil))
        pair.disconnect()
        #expect(pair.mac.outgoing == nil && pair.phone.incoming == nil)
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
        #expect(pair.mac.current?.left == [600_000, 597_000, 595_000])
        #expect(pair.saved[.iphone]!.count == 1 && pair.saved[.mac]!.count == 1)
        pair.wait(3)
        #expect(pair.phone.clocks(at: pair.time) == Clocks(white: 595_000, black: 594_000))
    }

    /// A slow connection costs nobody time: each device measures from the moment the move is on its screen.
    @Test func theWayOverTheAirCostsNothing() {
        var pair = LinkPair.playing()
        pair.play("e2e4", deliver: false)
        pair.wait(4)
        pair.deliver()
        pair.wait(1)
        pair.play("e7e5")
        #expect(pair.mac.current?.clocks == Clocks(white: 600_000, black: 601_000))
    }

    @Test func savedBeforeSentAndTheMacAnswers() {
        var pair = LinkPair.playing(mac: .black)
        let effects = pair.phone.perform(.move(Move(uci: "e2e4")!), at: pair.time)
        guard case .save = effects.first else { Issue.record("not saved first"); return }
        pair.take(effects, from: .iphone)
        let answer = LinkMessage(pair.wire[0].data)!
        pair.wire = []
        let answered = pair.mac.receive(answer, on: pair.mac.connection, at: pair.time)
        guard case .save = answered.first, case .send(.played(_, 0, "e2e4", 600_000)) = answered.last else {
            Issue.record("\(answered)")
            return
        }
    }

    @Test func checkmateEndsItOnBoth() {
        var pair = LinkPair.playing()
        for move in ["f2f3", "e7e5", "g2g4", "d8h4"] { pair.play(move) }
        #expect(pair.agrees && pair.mac.current?.game.outcome == Outcome(.black, .checkmate))
        #expect(!pair.mac.isLive && pair.mac.memory.open == nil && pair.phone.memory.open == nil)
        #expect(pair.sent.allSatisfy { if case .made(_, _, let event, _) = $0.message { !event.contains(":") } else { true } })
    }

    @Test(arguments: [LinkRole.mac, .iphone]) func resigning(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(9)
        pair.act(who, .resign)
        #expect(pair.agrees && pair.mac.current?.game.outcome?.reason == .resignation)
        // The device that ends it counts its own player's time. A clock running on the other one stops uncounted.
        #expect(pair.mac.current?.clocks == Clocks(white: 600_000, black: who == .iphone ? 591_000 : 600_000))
    }

    @Test(arguments: [LinkRole.mac, .iphone]) func onlyTheOwnDeviceCallsTime(loser: LinkRole) {
        var pair = LinkPair.playing(mac: loser == .mac ? .black : .white, clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.take(pair[loser.other].receive(.ping(id: nil, n: 0), on: pair[loser.other].connection, at: pair.time), from: loser.other)
        pair.take(pair[loser.other].tick(at: pair.time), from: loser.other)
        #expect(pair.mac.current?.isOver == false)
        pair.take(pair[loser].receive(.ping(id: nil, n: 0), on: pair[loser].connection, at: pair.time), from: loser)
        pair.take(pair[loser].tick(at: pair.time), from: loser)
        pair.deliver()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 1-0:time")
    }

    @Test func aMoveAfterTheTimeIsGoneIsNotPlayed() {
        var pair = LinkPair.playing(clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.act(.iphone, .move(Move(uci: "e7e5")!))
        #expect(pair.mac.current?.logText == "e2e4 1-0:time")
    }

    @Test func drawOffers() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.mac, .offerDraw)
        #expect(pair.phone.drawOffered)
        pair.play("e7e5") // the move answers it
        #expect(!pair.phone.drawOffered && !pair.mac.drawPending)
        pair.act(.iphone, .offerDraw)
        pair.act(.mac, .declineDraw)
        #expect(!pair.phone.drawPending && !pair.mac.drawOffered)
        pair.act(.iphone, .offerDraw)
        pair.act(.mac, .acceptDraw)
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 e7e5 1/2-1/2:agreement")
    }

    @Test(arguments: [LinkRole.mac, .iphone]) func offeredByOneAcceptedByTheOther(accepter: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(accepter.other, .offerDraw)
        pair.act(accepter, .acceptDraw)
        #expect(pair.agrees && pair.mac.current?.game.outcome == Outcome(.draw, .agreement))
    }

    @Test func bothOfferingIsADraw() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.mac, .offerDraw, deliver: false)
        pair.act(.iphone, .offerDraw)
        #expect(pair.agrees && pair.mac.current?.game.outcome == Outcome(.draw, .agreement))
    }

    @Test func anOfferThatArrivesLateDoesNotCount() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.mac, .offerDraw, deliver: false)
        pair.play("e7e5", deliver: false)
        pair.deliver()
        #expect(!pair.phone.drawOffered && !pair.mac.drawPending && pair.mac.current?.isOver == false)
    }

    @Test func theMacsEventCameFirst() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.iphone, .move(Move(uci: "e7e5")!), deliver: false)
        pair.act(.mac, .resign, deliver: false)
        pair.deliver()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 0-1:resignation")
    }

    @Test func aResignationCrossingTheMacsMoveIsSentAgain() {
        var pair = LinkPair.playing(mac: .black)
        pair.play("e2e4")
        pair.play("e7e5")
        pair.act(.iphone, .move(Move(uci: "g1f3")!))
        pair.act(.mac, .move(Move(uci: "b8c6")!), deliver: false)
        pair.act(.iphone, .resign, deliver: false)
        pair.deliver()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 e7e5 g1f3 b8c6 0-1:resignation")
    }
}

@Suite struct LinkRecoveryTests {
    /// The iPhone's move is confirmed while its resignation, made after it, is still on the way.
    @Test func aConfirmedMoveLeavesTheResignationAfterItUnconfirmed() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.act(.iphone, .move(Move(uci: "e7e5")!), deliver: false)
        pair.deliver(to: .mac)
        pair.act(.mac, .move(Move(uci: "g1f3")!), deliver: false)
        pair.act(.iphone, .resign, deliver: false)
        pair.deliver()
        #expect(pair.closed[.iphone] == [] && pair.agrees)
        #expect(pair.mac.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
    }
    /// The resignation crossed the Mac's move and was lost on the way, so only the second sending can save it.
    @Test func aResignationLostAfterCrossingIsStillKept() {
        var pair = LinkPair.playing(mac: .white)
        pair.play("e2e4")
        pair.act(.mac, .offerDraw)
        pair.play("e7e5")
        pair.act(.mac, .move(Move(uci: "g1f3")!), deliver: false)
        pair.act(.iphone, .resign, deliver: false)
        pair.wire.removeAll { $0.to == .mac } // the resignation
        pair.deliver(to: .iphone)
        #expect(pair.saved[.iphone]!.values.compactMap(LinkGame.init(record:)).first?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
    }

    @Test func aVoidedMoveOfAGameThatEndsWithoutOneIsNotKept() {
        var pair = LinkPair.playing(mac: .black)
        pair.act(.iphone, .move(Move(uci: "b1a3")!), deliver: false)
        pair.act(.mac, .resign, deliver: false)
        pair.deliver()
        #expect(pair.saved[.iphone]!.isEmpty && pair.saved[.mac]!.isEmpty)
        #expect(pair.phone.current?.game.moves.isEmpty == true && pair.agrees)
    }

    /// The Mac lost a move to a power cut, and the iPhone's latest game is by then another one.
    @Test func anOlderGameTheMacForgotAMoveOfIsRepairedWhenItOpens() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        let before = (games: pair.saved[.mac]!, memory: pair.memory[.mac]!)
        pair.play("e7e5")
        let id = pair.mac.current!.id
        pair.act(.mac, .finishLater)
        pair.act(.mac, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .accept)
        pair.disconnect()
        pair.mac = LinkMachine(role: .mac, device: "macdevic", memory: before.memory,
                               games: before.games.values.compactMap(LinkGame.init(record:)), seed: 5, begun: { "" })
        pair.connect()
        #expect(pair.mac.isLive && pair.phone.isLive && pair.agrees)
        #expect(pair.mac.current?.id == id && pair.mac.current?.logText == "e2e4 e7e5")
    }
    /// A Mac that forgot the iPhone's resignation in a power cut, and opens that game again. The iPhone, whose
    /// latest game is another one by then, is about to offer its own version back.
    private func forgottenResignation() -> LinkPair {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        let before = (games: pair.saved[.mac]!, memory: pair.memory[.mac]!)
        pair.act(.iphone, .resign)
        pair.act(.mac, .invite(side: .white, control: nil, start: nil))
        pair.act(.iphone, .accept)
        pair.disconnect()
        pair.mac = LinkMachine(role: .mac, device: "macdevic", memory: before.memory,
                               games: before.games.values.compactMap(LinkGame.init(record:)), seed: 5, begun: { "" })
        pair.connect(deliver: false)
        pair.deliver(to: .iphone) // the Mac's hello
        pair.deliver(to: .mac) // the iPhone's hello and its latest game
        pair.deliver(to: .iphone) // the Mac's game, which lacks the resignation
        return pair
    }

    @Test func aResignationTheMacForgotEndsTheGameAlsoAfterItsNextMove() {
        var pair = forgottenResignation()
        pair.act(.mac, .move(Move(uci: "g1f3")!), deliver: false)
        pair.deliver()
        #expect(pair.mac.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        #expect(pair.agrees && !pair.mac.isLive && !pair.phone.isLive && pair.closed[.iphone] == [])
    }

    @Test func aResignationTheMacForgotIsOfferedAgainAtTheNextConnection() {
        var pair = forgottenResignation()
        pair.act(.mac, .move(Move(uci: "g1f3")!), deliver: false)
        pair.disconnect() // the offer and the news of the move are lost
        pair.connect()
        #expect(pair.mac.current?.logText == "e2e4 e7e5 g1f3 1-0:resignation")
        #expect(pair.agrees && !pair.mac.isLive && !pair.phone.isLive)
    }

    @Test func aRepeatedGameDoesNotDropAMoveStillOnTheWay() {
        var pair = LinkPair.playing(mac: .black)
        pair.act(.iphone, .move(Move(uci: "e2e4")!), deliver: false)
        pair.again(from: .mac) { if case .game = $0 { true } else { false } }
        #expect(pair.phone.current?.logText == "e2e4" && pair.saved[.iphone]!.count == 1 && !pair.phone.isMyTurn)
        pair.deliver()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4" && pair.closed[.iphone] == [])
    }

    /// The Mac answers a move it has had already with the whole game, while the iPhone's clock runs.
    @Test func aRepeatedGameDoesNotGiveTimeBack() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        pair.play("g1f3")
        pair.wait(5)
        pair.again(from: .iphone) { if case .made = $0 { true } else { false } }
        pair.deliver()
        pair.wait(5)
        pair.play("b8c6")
        #expect(pair.phone.current?.clocks.black == 594_000 && pair.agrees) // 602 less 10, and 2 added
    }

    /// Rule 9: the clock running on the other device stops, and the time since the last move isn't counted.
    @Test func aRepeatedGameDoesNotCommitPartOfATurn() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        pair.play("g1f3")
        pair.wait(5)
        pair.again(from: .iphone) { if case .made = $0 { true } else { false } }
        pair.deliver()
        pair.wait(5)
        pair.act(.mac, .resign)
        #expect(pair.phone.current?.clocks.black == 602_000 && pair.agrees)
    }

    /// Nothing is kept of a game without a move, so the device that resigned may not even have it after a restart.
    @Test(arguments: [LinkRole.mac, .iphone]) func resigningBeforeTheFirstMoveHoldsWhenTheNewsIsLost(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.act(who, .resign, deliver: false)
        pair.disconnect()
        pair[who] = LinkMachine(role: who, device: who == .mac ? "macdevic" : "phonedev", memory: pair.memory[who]!,
                                seed: 5, begun: { "" })
        pair.connect()
        #expect(!pair.mac.isLive && !pair.phone.isLive && pair.mac.memory.open == nil && pair.phone.memory.open == nil)
        #expect(pair.saved[.mac]!.isEmpty && pair.saved[.iphone]!.isEmpty)
    }

    @Test func aLostConnectionStopsTheClockAndTheGameReopens() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(10)
        pair.disconnect()
        #expect(!pair.mac.isLive && !pair.phone.isLive)
        pair.wait(100)
        #expect(pair.phone.clocks(at: pair.time)?.black == 590_000)
        pair.connect()
        #expect(pair.mac.isLive && pair.phone.isLive && pair.agrees)
        #expect(pair.mac.current?.clocks.black == 590_000)
        pair.wait(2)
        pair.play("e7e5")
        #expect(pair.mac.current?.clocks.black == 590_000 && pair.agrees) // 588 and 2 added
    }

    @Test func theiPhoneWasAheadByItsMove() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(4)
        pair.act(.iphone, .move(Move(uci: "e7e5")!), deliver: false)
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 e7e5" && pair.mac.current?.clocks.black == 598_000)
    }

    @Test func aMacThatLostItsLastMoveGetsItBackWithItsClock() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.play("e7e5")
        let before = pair.saved[.mac]!
        pair.wait(10)
        pair.play("g1f3")
        pair.disconnect()
        pair.mac = LinkMachine(role: .mac, device: "macdevic", memory: pair.memory[.mac]!, games: before.values.compactMap(LinkGame.init(record:)),
                               seed: 3, begun: { "" })
        pair.connect()
        #expect(pair.agrees && pair.mac.current?.logText == "e2e4 e7e5 g1f3" && pair.mac.current?.clocks.white == 592_000)
    }

    @Test func aRestartedDeviceFindsItsGameAgain() {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.disconnect()
        pair.phone = LinkMachine(role: .iphone, device: "phonedev", memory: pair.memory[.iphone]!,
                                 games: pair.saved[.iphone]!.values.compactMap(LinkGame.init(record:)), seed: 4, begun: { "" })
        pair.connect()
        #expect(pair.phone.isLive && pair.agrees)
    }

    @Test(arguments: [LinkRole.mac, .iphone]) func finishLaterAndGoingOn(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.wait(3)
        let id = pair.mac.current!.id
        pair.act(who, .finishLater)
        #expect(!pair.mac.isLive && !pair.phone.isLive)
        pair.disconnect()
        pair.connect()
        #expect(!pair.mac.isLive && !pair.phone.isLive) // never back into a game that was left
        pair.act(who.other, .resume(id: id))
        #expect(pair[who].incoming?.resumes == id)
        pair.act(who, .accept)
        #expect(pair.mac.isLive && pair.phone.isLive && pair.agrees && pair.mac.current?.id == id)
        #expect(pair.mac.current?.clocks.black == 597_000)
    }

    @Test(arguments: [LinkRole.mac, .iphone]) func finishLaterWhileApart(who: LinkRole) {
        var pair = LinkPair.playing()
        pair.play("e2e4")
        pair.disconnect()
        pair.act(who, .finishLater)
        pair.connect()
        #expect(!pair.mac.isLive && !pair.phone.isLive && pair.mac.memory.open == nil && pair.phone.memory.open == nil)
    }

    /// The first move was on its way as the other device finished later and threw the empty game away.
    @Test(arguments: [LinkRole.mac, .iphone]) func aFirstMoveCrossingFinishLaterIsKept(mover: LinkRole) {
        var pair = LinkPair.playing(mac: mover == .mac ? .white : .black)
        pair.act(mover.other, .finishLater, deliver: false)
        pair.act(mover, .move(Move(uci: "a2a4")!), deliver: false)
        pair.deliver()
        #expect(pair.saved[.mac]!.count == 1 && pair.saved[.iphone]!.count == 1)
        #expect(pair.agrees && pair.mac.current?.logText == "a2a4" && !pair.mac.isLive && !pair.phone.isLive)
    }

    @Test func aGameWithoutAMoveIsThrownAway() {
        var pair = LinkPair.playing()
        pair.act(.mac, .finishLater)
        #expect(pair.mac.current == nil && pair.phone.current == nil && pair.saved[.mac]!.isEmpty)
    }

    @Test func aGameFinishedOnOneDeviceIsFinishedOnBoth() {
        var pair = LinkPair.playing(clock: "60")
        pair.play("e2e4")
        pair.wait(61)
        pair.act(.iphone, .move(Move(uci: "e7e5")!), deliver: false) // calls time; the news never arrives
        pair.disconnect()
        pair.connect()
        #expect(pair.agrees && pair.mac.current?.isOver == true && !pair.mac.isLive && !pair.phone.isLive)
    }
}
