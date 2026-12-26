import ChessCore
import Foundation
import Testing

/// The performance budget gives 5 s at the most for importing 1,000 games. Reading is one part of
/// that. `PGN_SPEED_GAMES=20000` measures the largest file the app accepts.
@Suite struct PGNSpeedTests {
    @Test func aLargeFileIsReadInTime() throws {
        let count = ProcessInfo.processInfo.environment["PGN_SPEED_GAMES"].flatMap(Int.init) ?? 1000
        var random = RandomGames(seed: 20)
        // A thousand different games, repeated as often as needed, written as Chess.com writes them.
        let games = (0..<min(count, 1000)).map { _ in random.game(annotated: false) }
        let data = Data(PGN.write((0..<count).map { games[$0 % games.count] }).utf8)
        let halfMoves = (0..<count).reduce(0) { $0 + games[$1 % games.count].moves.count }

        var file: PGNFile?
        let reading = try ContinuousClock().measure { file = try PGN.read(data) }
        let read = try #require(file)
        #expect(read.games.count == count && read.skipped.isEmpty)
        let writing = ContinuousClock().measure { _ = PGN.write(Array(read.games.prefix(1000))) }
        print("SPEED read \(count) games, \(halfMoves) half-moves, \(data.count / 1_000_000) MB in \(reading);",
              "wrote \(min(count, 1000)) in \(writing)")
        if count <= 1000 { #expect(reading < .seconds(5)) }
    }
}
