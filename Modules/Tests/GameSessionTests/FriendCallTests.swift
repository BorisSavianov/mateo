import ChessCore
import Foundation
import Testing
@testable import GameSession

/// A call between pretend people: what one sends reaches the others when the test says so.
@MainActor private final class Hall {
    final class Seat: FriendRoom {
        let person = UUID()
        weak var hall: Hall?
        weak var call: FriendCall?

        func send(_ data: Data, to other: UUID?) { hall?.waiting.append((data, person, other)) }
    }

    private(set) var seats: [Seat] = []
    var waiting: [(data: Data, from: UUID, to: UUID?)] = []

    func seat() -> Seat {
        let seat = Seat()
        seat.hall = self
        return seat
    }

    func join(_ seat: Seat) {
        seats.append(seat)
        tell()
    }

    func leave(_ seat: Seat) {
        seats.removeAll { $0 === seat }
        tell()
    }

    private func tell() {
        for seat in seats { seat.call?.present(Set(seats.map(\.person)).subtracting([seat.person])) }
    }

    /// Carries messages until nobody has anything left to do.
    func settle() async {
        for _ in 0..<200 {
            for seat in seats { await seat.call?.session.finishWork() }
            if waiting.isEmpty { return }
            while !waiting.isEmpty {
                let next = waiting.removeFirst()
                for seat in seats where seat.person != next.from && (next.to == nil || next.to == seat.person) {
                    seat.call?.received(next.data, from: next.from)
                }
            }
        }
        Issue.record("never settles")
    }
}

@MainActor @Suite struct FriendCallTests {
    private let timer = TestTimer(), story = Story(), hall = Hall()

    private struct Player {
        let call: FriendCall, seat: Hall.Seat, store: MemoryStore
        @MainActor var session: LinkedSession { call.session }
    }

    private func player(_ name: String, host: Bool, store: MemoryStore? = nil) -> Player {
        let seat = hall.seat(), store = store ?? MemoryStore(name, story)
        let call = FriendCall(isHost: host, room: seat, store: store, timer: timer)
        seat.call = call
        return Player(call: call, seat: seat, store: store)
    }

    private func two() async -> (Player, Player) {
        let first = player("first", host: true), second = player("second", host: false)
        hall.join(first.seat)
        hall.join(second.seat)
        await hall.settle()
        return (first, second)
    }

    private func playing(clock: TimeControl? = nil) async -> (Player, Player) {
        let (first, second) = await two()
        first.session.invite(side: .white, control: clock, start: nil)
        await hall.settle()
        second.session.accept()
        await hall.settle()
        return (first, second)
    }

    private func play(_ moves: String, _ white: Player, _ black: Player) async throws {
        for (index, word) in moves.split(separator: " ").enumerated() {
            try (index.isMultiple(of: 2) ? white : black).session.play(Move(uci: String(word))!)
            await hall.settle()
        }
    }

    private func kept(_ player: Player) async throws -> LinkGame {
        let records = await player.store.records
        #expect(records.count == 1)
        return try #require(records.values.first.flatMap { LinkGame(record: $0) })
    }

    @Test func aGameFromTheInvitationToMate() async throws {
        let (first, second) = await two()
        #expect(first.session.isConnected && second.session.isConnected && first.call.isFriendHere && second.call.isFriendHere)
        first.session.invite(side: .white, control: TimeControl("600+2"), start: nil)
        await hall.settle()
        #expect(second.session.invitation?.side == .white)
        second.session.accept()
        await hall.settle()
        try await play("f2f3 e7e5 g2g4 d8h4", first, second)
        #expect(first.session.state?.game.outcome == second.session.state?.game.outcome && first.session.state?.game.outcome != nil)
        for (player, side) in [(first, Side.white), (second, .black)] {
            let game = try await kept(player)
            #expect(game.play == .friend && game.logText == "f2f3 e7e5 g2g4 d8h4 0-1:checkmate" && game.isOver && player.session.human == side)
        }
    }

    @Test func aThirdPersonIsToldTheGameIsFull() async throws {
        let (first, second) = await playing()
        let third = player("third", host: false)
        hall.join(third.seat)
        await hall.settle()
        #expect(third.call.isFull && !third.session.isConnected && !first.call.isFull && !second.call.isFull)
        try await play("e2e4 e7e5", first, second)
        #expect(second.session.state?.logText == "e2e4 e7e5")
    }

    @Test func whenTheFriendLeavesTheCallTheGameIsKeptWithoutAResult() async throws {
        let (first, second) = await playing()
        try await play("e2e4 e7e5", first, second)
        hall.leave(second.seat)
        await hall.settle()
        #expect(!first.call.isFriendHere && !first.session.isConnected && first.session.state?.logText == "e2e4 e7e5")
        #expect(throws: GameState.EventError.paused) { try first.session.play(Move(uci: "d2d4")!) }
        #expect(try await kept(first).isOver == false)
    }

    @Test func theEndOfTheCallStopsEverything() async throws {
        let (first, second) = await playing()
        try await play("e2e4", first, second)
        first.call.ended()
        await first.session.finishWork()
        hall.waiting = []
        #expect(first.call.hasEnded && !first.session.isConnected)
        timer.advance(10_000)
        await Task.yield()
        first.call.present([second.seat.person])
        await first.session.finishWork()
        #expect(hall.waiting.isEmpty)
    }

    /// The one who leaves the front says nothing. The other notices the silence, and both carry on when they're back.
    @Test func leavingTheFrontAndComingBack() async throws {
        let (first, second) = await playing(clock: TimeControl("600+2"))
        try await play("e2e4 e7e5", first, second)
        second.call.away()
        await hall.settle()
        #expect(!second.session.isLive)
        for _ in 0..<4 {
            timer.advance(2_000)
            await Task.yield()
            await first.session.finishWork()
        }
        hall.waiting = []
        #expect(!first.session.isConnected)
        second.call.back()
        for _ in 0..<5 {
            await hall.settle()
            if first.session.isLive, second.session.isLive { break }
            timer.advance(1_100)
            await Task.yield()
        }
        #expect(first.session.isLive && second.session.isLive)
        try await play("g1f3", first, second)
        #expect(second.session.state?.logText == "e2e4 e7e5 g1f3")
    }

    /// The one who started the call has closed the app and opened it again, with nothing of the game in hand.
    @Test func theHostComesBackAfresh() async throws {
        let (first, second) = await playing()
        try await play("e2e4 e7e5", first, second)
        hall.leave(first.seat)
        await hall.settle()
        let again = player("again", host: true)
        hall.join(again.seat)
        await hall.settle()
        #expect(again.session.isConnected && second.session.isConnected)
        #expect(again.session.state?.logText == "e2e4 e7e5")
    }
}
