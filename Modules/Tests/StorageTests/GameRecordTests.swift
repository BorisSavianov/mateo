import ChessCore
import Foundation
@testable import Storage
import Testing

@Suite struct GameRecordTests {
    let example = try! GameRecord(Data(exampleGame.utf8))

    @Test func readsTheExample() {
        #expect(example.id == "50d858e0985ecc7f60418aaf0cc5ab58")
        #expect(example.kind == .computer)
        #expect(example.isFinished)
        #expect(example.you == .white)
        #expect(example.computer == ComputerPlayer(setting: 1067, label: 1000))
        #expect(example.halfMoves == 7)
        #expect(example.now == [584_500, 588_300])
        #expect(example.left.count == 11 && example.left[6] == nil && example.left[0] == 600_000)
        #expect(!example.isDeleted)
    }

    /// The value in section 19.
    @Test func remembersWhatADeletionHasSeen() { #expect(example.seen == "67fb6d3c7b1c9d62") }

    @Test func aNewGameHasEveryKeyOfTheReference() throws {
        let begun = Date(timeIntervalSince1970: 1_799_170_930)
        let computer = ComputerPlayer(setting: 1067, label: 1000, opening: ["e2e4", "e7e5"], pace: "instant")
        let game = GameRecord.againstComputer(id: "a", begun: begun, zone: TimeZone(secondsFromGMT: 7200)!, start: nil, clock: "600+0",
                                              human: .black, computer: computer)
        #expect(game.json.text == #"""
        {"aids":[],"begun":"2027-01-05T19:42:10+02:00","black":{},"clock":"600+0","del":{"at":[0,""],"on":false,"seen":null},"id":"a","kind":"computer","left":[],"log":"","notes":{"you":["b",[0,""]]},"now":null,"of":null,"played":[0,""],"start":null,"v":1,"white":{"engine":"maia3-23m-1","label":1000,"opening":"e2e4 e7e5","pace":"instant","setting":1067,"style":"natural"}}
        """#)
        #expect(game.computer == computer)
        #expect(game.you == .black)
    }

    /// Data reference, section 3: Stockfish has no setting, label or style.
    @Test func stockfishIsWrittenByItsNameAlone() throws {
        let game = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: .stockfish)
        #expect(game.json["black"] == .object(["engine": .string("stockfish-19")]))
        #expect(game.computer?.isStockfish == true)
        #expect(game.again(begun: .now)?.computer?.isStockfish == true)
        let maia = GameRecord.againstComputer(begun: .now, clock: nil, human: .white, computer: ComputerPlayer(setting: 1067, label: 1000))
        #expect(maia.computer?.isStockfish == false)
    }

    @Test func keepsKeysItDoesNotKnow() throws {
        var text = exampleGame
        text.replace("\"of\": null,", with: "\"of\": null, \"later\": {\"x\": [1, 2.5]},")
        let game = try GameRecord(Data(text.utf8))
        #expect(game.json.text.contains(#""later":{"x":[1,2.5]}"#))
    }

    @Test(arguments: ["{}", "[]", #"{"v":1}"#, #"{"v":1,"id":"a"}"#, #"{"v":1,"id":"a","log":7}"#])
    func refusesWhatIsNoGame(text: String) { #expect(throws: (any Error).self) { try GameRecord(Data(text.utf8)) } }

    @Test func randomIDsAre32HexDigits() {
        let ids = (0..<100).map { _ in GameRecord.newID() }
        #expect(Set(ids).count == 100)
        #expect(ids.allSatisfy { $0.count == 32 && $0.allSatisfy { "0123456789abcdef".contains($0) } })
    }
}
