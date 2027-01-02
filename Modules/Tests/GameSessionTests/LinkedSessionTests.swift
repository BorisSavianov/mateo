import ChessCore
import Foundation
import Testing
@testable import GameSession

/// What both stores and channels did, in the order it happened.
@MainActor final class Story {
    var lines: [String] = []
}

actor MemoryStore: LinkStore {
    let name: String
    let story: Story
    var records: [String: Data] = [:]
    var memory = LinkMemory()
    var isFull = false

    init(_ name: String, _ story: Story) { (self.name, self.story) = (name, story) }

    func fill() { isFull = true }

    func save(_ record: Data) async throws {
        if isFull { throw Broken() }
        records[LinkGame(record: record)!.id] = record
        await MainActor.run { story.lines.append("\(name) saves") }
    }

    func discard(_ id: String) async throws { records[id] = nil }
    func remember(_ memory: LinkMemory) async throws { self.memory = memory }
}

/// Carries what one session sends to the other, when the test says so.
@MainActor final class Loop: LinkChannel {
    let name: String
    let story: Story
    var waiting: [Data] = []
    var isClosed = false

    init(_ name: String, _ story: Story) { (self.name, self.story) = (name, story) }

    func send(_ message: Data) {
        guard !isClosed else { return }
        waiting.append(message)
        if case .made? = LinkMessage(message) { story.lines.append("\(name) sends made") }
        if case .played? = LinkMessage(message) { story.lines.append("\(name) sends played") }
    }

    func close() { isClosed = true }
}

@MainActor @Suite struct LinkedSessionTests {
    let timer = TestTimer(), story = Story()

    private struct Table {
        let host: LinkedSession, guest: LinkedSession
        let macStore: MemoryStore, phoneStore: MemoryStore
        var macLoop: Loop, phoneLoop: Loop

        /// Carries messages until neither has anything left to do.
        @MainActor func settle() async {
            for _ in 0..<100 {
                await host.finishWork()
                await guest.finishWork()
                if macLoop.waiting.isEmpty, phoneLoop.waiting.isEmpty { return }
                while !macLoop.waiting.isEmpty { guest.received(macLoop.waiting.removeFirst(), from: phoneLoop) }
                while !phoneLoop.waiting.isEmpty { host.received(phoneLoop.waiting.removeFirst(), from: macLoop) }
            }
            Issue.record("never settles")
        }
    }

    private func table() async -> Table {
        let macStore = MemoryStore("mac", story), phoneStore = MemoryStore("phone", story)
        let table = Table(
            host: LinkedSession(role: .host, device: "macdevic", store: macStore, timer: timer),
            guest: LinkedSession(role: .guest, device: "phonedev", store: phoneStore, timer: timer),
            macStore: macStore, phoneStore: phoneStore, macLoop: Loop("mac", story), phoneLoop: Loop("phone", story))
        table.host.opened(table.macLoop)
        table.guest.opened(table.phoneLoop)
        await table.settle()
        return table
    }

    private func playing(clock: TimeControl? = TimeControl("600+2")) async -> Table {
        let table = await table()
        table.host.invite(side: .white, control: clock, start: nil)
        await table.settle()
        table.guest.accept()
        await table.settle()
        return table
    }

    @Test func aGameAsTheScreenSeesIt() async throws {
        let table = await table()
        #expect(table.host.isConnected && table.guest.isConnected && !table.host.isLive)
        var changes = 0
        table.guest.onChange = { changes += 1 }
        table.host.invite(side: .white, control: TimeControl("600+2"), start: nil)
        await table.settle()
        #expect(table.host.isInviting && table.guest.invitation?.side == .white && changes > 0)
        table.guest.accept()
        await table.settle()
        #expect(table.host.isLive && table.guest.isLive && table.host.human == .white && table.guest.human == .black)
        #expect(table.host.isYourTurn && !table.guest.isYourTurn)
        try table.host.play(Move(uci: "e2e4")!)
        #expect(table.host.state?.logText == "e2e4" && !table.host.isYourTurn)
        await table.settle()
        #expect(table.guest.state?.logText == "e2e4" && table.guest.isYourTurn && table.guest.isClockRunning)
        timer.advance(3_000)
        #expect(table.guest.clocks == Clocks(white: 600_000, black: 597_000))
        #expect(throws: GameState.EventError.notYourTurn) { try table.host.play(Move(uci: "d2d4")!) }
        #expect(throws: GameState.EventError.illegal) { try table.guest.play(Move(uci: "e7e4")!) }
        try table.guest.play(Move(uci: "e7e5")!)
        await table.settle()
        #expect(table.host.state?.logText == "e2e4 e7e5" && table.host.clocks?.black == 599_000)
    }

    @Test func savedBeforeItIsSent() async throws {
        let table = await playing()
        try table.host.play(Move(uci: "e2e4")!)
        await table.settle()
        story.lines = []
        try table.guest.play(Move(uci: "e7e5")!)
        await table.settle()
        #expect(story.lines == ["phone saves", "phone sends made", "mac saves", "mac sends played"])
        #expect(await table.macStore.memory.open != nil)
    }

    @Test func aFullDeviceDoesNotStopTheGame() async throws {
        let table = await playing()
        await table.phoneStore.fill()
        try table.host.play(Move(uci: "e2e4")!)
        await table.settle()
        #expect(table.guest.isUnsaved && !table.host.isUnsaved && table.guest.state?.logText == "e2e4")
    }

    @Test func theTimerCallsTime() async throws {
        let table = await playing(clock: TimeControl("60"))
        try table.host.play(Move(uci: "e2e4")!)
        await table.settle()
        // Both say they're still there while the minute passes.
        for _ in 0..<31 {
            timer.advance(2_000)
            for _ in 0..<20 { await Task.yield() }
            await table.settle()
        }
        #expect(table.guest.state?.logText == "e2e4 1-0:time")
        #expect(table.host.state?.logText == "e2e4 1-0:time" && !table.host.isLive)
    }

    @Test func silenceClosesTheChannelAndAnotherOneGoesOn() async throws {
        var table = await playing()
        try table.host.play(Move(uci: "e2e4")!)
        await table.settle()
        timer.advance(7_000)
        for _ in 0..<20 { await Task.yield() }
        await table.host.finishWork()
        await table.guest.finishWork()
        #expect(table.macLoop.isClosed && table.phoneLoop.isClosed && !table.host.isConnected && !table.guest.isLive)
        #expect(table.guest.clocks?.black == 593_000)
        table.host.closed(table.macLoop)
        table.guest.closed(table.phoneLoop)
        (table.macLoop, table.phoneLoop) = (Loop("mac", story), Loop("phone", story))
        table.host.opened(table.macLoop)
        table.guest.opened(table.phoneLoop)
        await table.settle()
        #expect(table.host.isLive && table.guest.isLive && table.host.clocks?.black == 593_000)
    }

    @Test func leavingTheAppStopsTheClockAndClosesTheChannel() async throws {
        let table = await playing()
        try table.host.play(Move(uci: "e2e4")!)
        await table.settle()
        timer.advance(4_000)
        table.guest.leave()
        await table.guest.finishWork()
        #expect(table.phoneLoop.isClosed && !table.guest.isConnected && table.guest.clocks?.black == 596_000)
        timer.advance(60_000)
        #expect(table.guest.clocks?.black == 596_000)
    }

    @Test func aMessageFromAnEarlierChannelIsIgnored() async throws {
        var table = await playing()
        try table.host.play(Move(uci: "e2e4")!)
        await table.host.finishWork()
        let late = table.macLoop.waiting, old = table.phoneLoop
        table.macLoop.waiting = []
        (table.macLoop, table.phoneLoop) = (Loop("mac", story), Loop("phone", story))
        table.host.opened(table.macLoop)
        table.guest.opened(table.phoneLoop)
        await table.settle()
        let before = table.guest.state?.logText
        for data in late { table.guest.received(data, from: old) }
        await table.guest.finishWork()
        #expect(table.guest.state?.logText == before)
    }
}
