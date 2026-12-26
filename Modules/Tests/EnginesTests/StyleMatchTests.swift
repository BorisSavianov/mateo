import ChessCore
@testable import Engines
import Foundation
import Testing

/// The matches of milestone 4. They take an hour or two, so they run only when asked:
/// `MATEO_MATCH=aggressive,solid,tricky,resign swift test -c release --filter StyleMatchTests`.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MATEO_MATCH"] != nil)) struct StyleMatchTests {
    static let wanted = Set((ProcessInfo.processInfo.environment["MATEO_MATCH"] ?? "").split(separator: ",").map(String.init))

    /// `MATEO_PAIRS=250-1000 MATEO_SETTINGS=1800` plays other games than the first 500, or fewer settings.
    static let pairs: Range<Int> = {
        let ends = (ProcessInfo.processInfo.environment["MATEO_PAIRS"] ?? "").split(separator: "-").compactMap { Int($0) }
        return ends.count == 2 ? ends[0]..<ends[1] : 0..<250
    }()
    static let settings = (ProcessInfo.processInfo.environment["MATEO_SETTINGS"] ?? "800,1200,1800").split(separator: ",").compactMap { Int($0) }

    struct Count { var moves = 0, checks = 0, trades = 0, castled = 0 }

    /// 500 games of each style against natural at the same setting. Two games share their first four half-moves, and
    /// the style has the other colour in the second.
    @Test(arguments: Style.allCases.filter { $0 != .natural && wanted.contains($0.rawValue) }, settings)
    func playsAsStronglyAsItsLabelSays(style: Style, setting: Int) async throws {
        let stockfish = style == .tricky ? try Stockfish(network: StockfishTests.network, searches: 4) : nil
        let maia = try await TestModel.maia.value
        let natural = ComputerOpponent(maia: maia, setting: setting)
        let styled = ComputerOpponent(maia: maia, stockfish: stockfish, setting: setting, style: style)
        var pairs: [Double] = [], counts = [Count(), Count()], unfinished = 0
        for pair in Self.pairs {
            var score = 0.0
            for side in [Side.white, .black] {
                var game = Game(), log = ""
                while game.outcome == nil, game.moves.count < 240 {
                    let opening = game.moves.count < 4, own = !opening && game.position.sideToMove == side
                    let id = opening ? "\(setting) \(pair)" : "\(setting) \(pair) \(side)"
                    let move = try await (own ? styled : natural).reply(id: id, log: log, game: game).move
                    let before = game.position
                    try game.play(move)
                    log += (log.isEmpty ? "" : " ") + move.uci
                    if opening { continue }
                    let index = own ? 0 : 1
                    counts[index].moves += 1
                    if game.position.isCheck { counts[index].checks += 1 }
                    if StyleRules.isEvenTrade(move, in: before) { counts[index].trades += 1 }
                    if before.rookMove(castling: move) != nil { counts[index].castled += 1 }
                }
                if game.outcome == nil { unfinished += 1 }
                switch game.outcome?.result {
                case .white?: score += side == .white ? 1 : 0
                case .black?: score += side == .black ? 1 : 0
                default: score += 0.5
                }
            }
            pairs.append(score / 2)
        }
        let mean = pairs.reduce(0, +) / Double(pairs.count)
        let error = (pairs.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(pairs.count - 1) / Double(pairs.count)).squareRoot()
        func rating(_ share: Double) -> Double { -400 * log10(1 / min(max(share, 0.001), 0.999) - 1) }
        func per100(_ value: KeyPath<Count, Int>, _ index: Int) -> Double { 100 * Double(counts[index][keyPath: value]) / Double(counts[index].moves) }
        let checks = per100(\.checks, 0) / per100(\.checks, 1), trades = per100(\.trades, 0) / per100(\.trades, 1)
        print("MATCH \(style) at \(setting): \(rating(mean).formatted(.number.precision(.fractionLength(0)))) points",
              "(\(rating(mean - 2 * error).rounded()) to \(rating(mean + 2 * error).rounded())), checks × \(checks), even trades × \(trades),",
              "(\(counts[0].checks) and \(counts[1].checks) checks, \(counts[0].trades) and \(counts[1].trades) trades),",
              "castled \(counts[0].castled) against \(counts[1].castled), \(unfinished) not finished")
        #expect(abs(rating(mean) - Double(style.bonus)) <= 50)
        if style == .aggressive { #expect(checks >= 1.25) }
        if style == .solid { #expect(trades >= 1.3) }
        await stockfish?.close()
    }

    /// 300 games played on from where the computer would give up, by the human-like opponent on both sides at the
    /// level of "About 1000". It should save fewer than 30.
    @Test(.enabled(if: wanted.contains("resign"))) func resignsOnlyGamesItWouldLose() async throws {
        let stockfish = try Stockfish(network: StockfishTests.network)
        let opponent = ComputerOpponent(maia: try await TestModel.maia.value, setting: 1067)
        var given = 0, saved = 0, won = 0, played = 0
        while given < 300, played < 3000 {
            var game = Game(), log = "", loser: Side?
            played += 1
            while game.outcome == nil, game.moves.count < 400 {
                if loser == nil, try await stockfish.resigns(in: game) { loser = game.position.sideToMove }
                let move = try await opponent.reply(id: "resign \(played)", log: log, game: game).move
                try game.play(move)
                log += (log.isEmpty ? "" : " ") + move.uci
            }
            guard let loser else { continue }
            given += 1
            let result = game.outcome?.result
            if result == nil || result == .draw || result == (loser == .white ? .white : .black) { saved += 1 }
            if result == (loser == .white ? .white : .black) { won += 1 }
        }
        print("MATCH resigning: \(given) games given up of \(played), \(saved) would have been saved, \(won) of them won")
        #expect(given == 300)
        #expect(saved < 30)
        await stockfish.close()
    }
}
