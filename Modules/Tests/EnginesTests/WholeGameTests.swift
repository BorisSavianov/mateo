import ChessCore
@testable import Engines
import Foundation
import GameSession
import Testing

/// Whole games take minutes, so they run only when asked: `MATEO_LONG=1 swift test -c release --filter WholeGameTests`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MATEO_LONG"] != nil))
struct WholeGameTests {
    /// 1,000 positions from real Lichess games (CC0) between players rated 1000 to 1280, in which one side has been
    /// at least five points ahead for six half-moves. Both sides play on at setting 800.
    @Test func winsWonGamesAsOftenAsPlanned() async throws {
        let lines = try String(decoding: TestModel.fixture("won", "txt"), as: UTF8.self).split(separator: "\n")
        let opponent = ComputerOpponent(maia: try await TestModel.maia.value, setting: 800)
        let maia = opponent.maia
        var ends: [EndReason: Int] = [:], won = 0, unfinished = 0, forced = 0, avoidable = 0
        for (number, line) in lines.enumerated() {
            let leader: Side = line.first == "w" ? .white : .black
            var game = try TestModel.game(line.dropFirst(2)), log = String(line.dropFirst(2)), half = 0
            while game.outcome == nil, half < 240 {
                let move: Move
                if game.position.sideToMove == leader {
                    move = try await opponent.reply(id: "\(number)", log: log, game: game).move
                } else {
                    let chances = try await maia.chances(in: game, player: 800, opponent: 800)
                    move = try #require(MoveChoice.draw(chances, number: MoveChoice.number(id: "\(number)", log: log)))
                }
                let lead = game.position.materialBalance * (leader == .white ? 1 : -1), byLeader = game.position.sideToMove == leader
                let before = game
                try game.play(move)
                if byLeader, lead >= 5, game.outcome?.reason == .repetition {
                    // Allowed only if every legal move would repeat the position.
                    let others = before.position.legalMoves().filter { other in
                        var next = before
                        try? next.play(other)
                        return next.outcome?.reason != .repetition
                    }
                    if others.isEmpty { forced += 1 } else { avoidable += 1 }
                    print("Repeated far ahead: \(before.position.fen) \(move.uci), other moves: \(others.map(\.uci))")
                }
                log += " " + move.uci
                half += 1
            }
            guard let outcome = game.outcome else { unfinished += 1; continue }
            ends[outcome.reason, default: 0] += 1
            if outcome.result == (leader == .white ? .white : .black) { won += 1 }
        }
        print("Won positions at 800: \(won) of \(lines.count) won, \(ends), \(unfinished) not finished, repeated far ahead: \(forced) forced, \(avoidable) avoidable")
        #expect(lines.count == 1000)
        #expect(won >= 680)
        #expect(ends[.stalemate, default: 0] <= 90)
        #expect(avoidable == 0)
    }

    final class NoStore: GameStore { func save(_ snapshot: GameSnapshot) async throws {} }

    struct Player: Opponent {
        let computer: ComputerOpponent
        func reply(to request: ReplyRequest) async throws -> Reply {
            let reply = try await computer.reply(id: request.id, log: request.log, game: request.game)
            return Reply(move: reply.move, likeliest: reply.likeliest)
        }
    }

    /// 1,000 games from the first move to the end, each run by a GameSession. The logs are written to the folder in
    /// MATEO_LONG if it is one, so that another program can judge them.
    @MainActor @Test func aThousandGamesEndByTheRules() async throws {
        let maia = try await TestModel.maia.value
        var logs: [String] = [], ends: [EndReason: Int] = [:]
        for number in 0..<1000 {
            let setting = [600, 1000, 1600, 2200][number % 4], id = "game \(number)"
            let computer = ComputerOpponent(maia: maia, setting: setting)
            let human: Side = number.isMultiple(of: 2) ? .white : .black
            let session = GameSession(id: id, state: GameState(control: TimeControl("600+5")), human: human, pace: .instant,
                                      opponent: Player(computer: computer), store: NoStore())
            session.enter()
            while session.state.game.outcome == nil {
                if session.isYourTurn {
                    let reply = try await computer.reply(id: id, log: session.state.logText, game: session.state.game)
                    try session.play(reply.move)
                }
                while session.isThinking { try await Task.sleep(for: .microseconds(200)) }
                try #require(!session.opponentFailed)
            }
            logs.append(session.state.logText)
            ends[session.state.game.outcome!.reason, default: 0] += 1
        }
        print("1,000 games: \(ends), longest \(logs.map { $0.split(separator: " ").count - 1 }.max()!) half-moves")
        var isFolder: ObjCBool = false
        if let folder = ProcessInfo.processInfo.environment["MATEO_LONG"],
           FileManager.default.fileExists(atPath: folder, isDirectory: &isFolder), isFolder.boolValue {
            try logs.joined(separator: "\n").write(toFile: folder + "/games.txt", atomically: true, encoding: .utf8)
        }
        #expect(logs.count == 1000)
    }
}
