import ChessCore
import Foundation
import Testing

/// Nothing in a file may crash the app, or make it work far longer than the file's size calls for.
@Suite struct PGNHostileTests {
    /// Reads, then does with every game what the app would: the ID, the date, writing and re-reading.
    static func use(_ data: Data) throws {
        let file = try PGN.read(data)
        #expect(file.games.count + file.skipped.count <= max(file.found, 0) + 1)
        for game in file.games {
            #expect(game.recordID.count == 32)
            _ = (game.begun, game.timeControl, game.white, game.black, game.whiteRating, game.blackRating)
            let again = try PGN.read(Data(game.pgn.utf8))
            // What the reader accepted, it can write and read back.
            try #require(again.games.map(\.moves) == [game.moves], "\(game.pgn)")
        }
    }

    /// Pieces that PGN is made of, to be put where they don't belong.
    static let splinters = ["{", "}", "(", ")", "[", "]", "\"", "\\", "*", "$", ";", "%", "\n\n", "\r\n", " ", "1-0", "0-0-0", "[%clk ",
                            "[%eval #", "[Event \"", "[FEN \"", "[Variant \"", "[Result \"", "9999999999999999999999", "\u{FEFF}", "é",
                            "x", "=Q", "O-O", "e4", "--", "!?", "....", "\0", "8/8/8/8/8/8/8/8 w KQkq - 0 1", ":", ".", "-", "#"]

    static func mutate(_ bytes: inout [UInt8], _ random: inout SplitMix) {
        for _ in 0..<Int.random(in: 1...12, using: &random) {
            let at = Int.random(in: 0...bytes.count, using: &random)
            let length = Int.random(in: 1...40, using: &random)
            let end = min(at + length, bytes.count)
            switch Int.random(in: 0..<6, using: &random) {
            case 0: bytes.removeSubrange(at..<end)
            case 1: bytes.insert(contentsOf: bytes[at..<end], at: Int.random(in: 0...bytes.count, using: &random))
            case 2: bytes.insert(contentsOf: splinters.randomElement(using: &random)!.utf8, at: at)
            case 3: bytes.replaceSubrange(at..<end, with: (at..<end).map { _ in UInt8.random(in: 0...255, using: &random) })
            case 4: bytes.removeSubrange(at...)
            default: if at < bytes.count { bytes[at] = UInt8.random(in: 0...255, using: &random) }
            }
        }
    }

    @Test func mutatedValidFilesNeverCrash() throws {
        var games = RandomGames(seed: 11)
        let random = PGN.write((0..<3).map { _ in games.game(length: 30) })
        let sources = [PGNReaderTests.chessCom, PGNReaderTests.lichess, PGNWriterTests.rich, random]
        var generator = SplitMix(state: 99)
        for round in 0..<4000 {
            var bytes = [UInt8]((sources[round % sources.count] + "\n" + sources[(round / 4) % sources.count]).utf8)
            Self.mutate(&bytes, &generator)
            try Self.use(Data(bytes))
        }
    }

    @Test func randomBytesNeverCrash() throws {
        var random = SplitMix(state: 5)
        for _ in 0..<300 {
            try Self.use(Data((0..<Int.random(in: 0...2000, using: &random)).map { _ in UInt8.random(in: 0...255, using: &random) }))
        }
        for _ in 0..<300 {
            let text = (0..<200).map { _ in Self.splinters.randomElement(using: &random)! }.joined()
            try Self.use(Data(text.utf8))
        }
    }

    /// Each of these once stands for a way to make a careless reader take quadratic time.
    @Test(arguments: [
        "{", "(", ")", "[", "]", "\"", "$", "$1 ", "1.", "!", "[%", "{[%clk ", "{}", "; \n", "[Event \"", "[a \"b\"]", "[a \"b\"]\n",
        "\n\n[", "{\n\n[x \"", "1-0 ", "* ", "e4 (", "1. e4 {a} ", "1. e4 (1. d4) ", "Nf3 Nf6 Ng1 Ng8 ", "\\\"", "%\n",
    ])
    func repeatedSplintersAreReadQuickly(splinter: String) throws {
        let count = 1_000_000 / splinter.utf8.count
        for prefix in ["", "[Event \"x\"]\n\n1. e4 ", "1. e4 {"] {
            let data = Data((prefix + String(repeating: splinter, count: count)).utf8)
            let time = try ContinuousClock().measure { _ = try PGN.read(data) }
            #expect(time < .seconds(5), "\(prefix)\(splinter)")
        }
    }

    @Test func aGiantOfEveryKindIsRefusedOrCut() throws {
        let tag = "[Event \"" + String(repeating: "a", count: 300_000) + "\"]\n\n1. e4 *"
        #expect(try PGN.read(Data(tag.utf8)).skipped.map(\.kind) == [.tooLong])
        let word = "1. " + String(repeating: "N", count: 200_000) + " *"
        let file = try PGN.read(Data(word.utf8))
        #expect(file.skipped.count == 1 && file.games.isEmpty)
        // A reported move is cut short, so that no message can be huge.
        let long = try PGN.read(Data("1. e4 \(String(repeating: "q", count: 1000)) *".utf8))
        #expect(long.skipped.first?.text?.count == 12)
    }

    @Test func manyBrokenGamesAreEachReported() throws {
        let file = try PGN.read(Data(String(repeating: "[Event \"x\"]\n\n1. e5 *\n\n", count: 1000).utf8))
        #expect(file.found == 1000 && file.skipped.count == 1000)
        #expect(file.skipped.map(\.game) == Array(1...1000))
        #expect(file.skipped.map(\.line) == (0..<1000).map { $0 * 4 + 3 })
    }
}
