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
        let mac: LinkedSession, phone: LinkedSession
        let macStore: MemoryStore, phoneStore: MemoryStore
        var macLoop: Loop, phoneLoop: Loop

        /// Carries messages until neither has anything left to do.
        @MainActor func settle() async {
            for _ in 0..<100 {
                await mac.finishWork()
                await phone.finishWork()
                if macLoop.waiting.isEmpty, phoneLoop.waiting.isEmpty { return }
                while !macLoop.waiting.isEmpty { phone.received(macLoop.waiting.removeFirst(), from: phoneLoop) }
                while !phoneLoop.waiting.isEmpty { mac.received(phoneLoop.waiting.removeFirst(), from: macLoop) }
            }
            Issue.record("never settles")
        }
    }

    private func table() async -> Table {
        let macStore = MemoryStore("mac", story), phoneStore = MemoryStore("phone", story)
        let table = Table(
            mac: LinkedSession(role: .mac, device: "macdevic", store: macStore, timer: timer),
            phone: LinkedSession(role: .iphone, device: "phonedev", store: phoneStore, timer: timer),
            macStore: macStore, phoneStore: phoneStore, macLoop: Loop("mac", story), phoneLoop: Loop("phone", story))
        table.mac.opened(table.macLoop)
        table.phone.opened(table.phoneLoop)
        await table.settle()
        return table
    }

    private func playing(clock: TimeControl? = TimeControl("600+2")) async -> Table {
        let table = await table()
        table.mac.invite(side: .white, control: clock, start: nil)
        await table.settle()
        table.phone.accept()
        await table.settle()
        return table
    }

    @Test func aGameAsTheScreenSeesIt() async throws {
        let table = await table()
        #expect(table.mac.isConnected && table.phone.isConnected && !table.mac.isLive)
        var changes = 0
        table.phone.onChange = { changes += 1 }
        table.mac.invite(side: .white, control: TimeControl("600+2"), start: nil)
        await table.settle()
        #expect(table.mac.isInviting && table.phone.invitation?.side == .white && changes > 0)
        table.phone.accept()
        await table.settle()
        #expect(table.mac.isLive && table.phone.isLive && table.mac.human == .white && table.phone.human == .black)
        #expect(table.mac.isYourTurn && !table.phone.isYourTurn)
        try table.mac.play(Move(uci: "e2e4")!)
        #expect(table.mac.state?.logText == "e2e4" && !table.mac.isYourTurn)
        await table.settle()
        #expect(table.phone.state?.logText == "e2e4" && table.phone.isYourTurn && table.phone.isClockRunning)
        timer.advance(3_000)
        #expect(table.phone.clocks == Clocks(white: 600_000, black: 597_000))
        #expect(throws: GameState.EventError.notYourTurn) { try table.mac.play(Move(uci: "d2d4")!) }
        #expect(throws: GameState.EventError.illegal) { try table.phone.play(Move(uci: "e7e4")!) }
        try table.phone.play(Move(uci: "e7e5")!)
        await table.settle()
        #expect(table.mac.state?.logText == "e2e4 e7e5" && table.mac.clocks?.black == 599_000)
    }

    @Test func savedBeforeItIsSent() async throws {
        let table = await playing()
        try table.mac.play(Move(uci: "e2e4")!)
        await table.settle()
        story.lines = []
        try table.phone.play(Move(uci: "e7e5")!)
        await table.settle()
        #expect(story.lines == ["phone saves", "phone sends made", "mac saves", "mac sends played"])
        #expect(await table.macStore.memory.open != nil)
    }

    @Test func aFullDeviceDoesNotStopTheGame() async throws {
        let table = await playing()
        await table.phoneStore.fill()
        try table.mac.play(Move(uci: "e2e4")!)
        await table.settle()
        #expect(table.phone.isUnsaved && !table.mac.isUnsaved && table.phone.state?.logText == "e2e4")
    }

    @Test func theTimerCallsTime() async throws {
        let table = await playing(clock: TimeControl("60"))
        try table.mac.play(Move(uci: "e2e4")!)
        await table.settle()
        // Both say they're still there while the minute passes.
        for _ in 0..<31 {
            timer.advance(2_000)
            for _ in 0..<20 { await Task.yield() }
            await table.settle()
        }
        #expect(table.phone.state?.logText == "e2e4 1-0:time")
        #expect(table.mac.state?.logText == "e2e4 1-0:time" && !table.mac.isLive)
    }

    @Test func silenceClosesTheChannelAndAnotherOneGoesOn() async throws {
        var table = await playing()
        try table.mac.play(Move(uci: "e2e4")!)
        await table.settle()
        timer.advance(7_000)
        for _ in 0..<20 { await Task.yield() }
        await table.mac.finishWork()
        await table.phone.finishWork()
        #expect(table.macLoop.isClosed && table.phoneLoop.isClosed && !table.mac.isConnected && !table.phone.isLive)
        #expect(table.phone.clocks?.black == 593_000)
        table.mac.closed(table.macLoop)
        table.phone.closed(table.phoneLoop)
        (table.macLoop, table.phoneLoop) = (Loop("mac", story), Loop("phone", story))
        table.mac.opened(table.macLoop)
        table.phone.opened(table.phoneLoop)
        await table.settle()
        #expect(table.mac.isLive && table.phone.isLive && table.mac.clocks?.black == 593_000)
    }

    @Test func leavingTheAppStopsTheClockAndClosesTheChannel() async throws {
        let table = await playing()
        try table.mac.play(Move(uci: "e2e4")!)
        await table.settle()
        timer.advance(4_000)
        table.phone.leave()
        await table.phone.finishWork()
        #expect(table.phoneLoop.isClosed && !table.phone.isConnected && table.phone.clocks?.black == 596_000)
        timer.advance(60_000)
        #expect(table.phone.clocks?.black == 596_000)
    }

    @Test func aMessageFromAnEarlierChannelIsIgnored() async throws {
        var table = await playing()
        try table.mac.play(Move(uci: "e2e4")!)
        await table.mac.finishWork()
        let late = table.macLoop.waiting, old = table.phoneLoop
        table.macLoop.waiting = []
        (table.macLoop, table.phoneLoop) = (Loop("mac", story), Loop("phone", story))
        table.mac.opened(table.macLoop)
        table.phone.opened(table.phoneLoop)
        await table.settle()
        let before = table.phone.state?.logText
        for data in late { table.phone.received(data, from: old) }
        await table.phone.finishWork()
        #expect(table.phone.state?.logText == before)
    }
}
