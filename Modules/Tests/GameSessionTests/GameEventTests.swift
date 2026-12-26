import ChessCore
import GameSession
import Testing

@Suite struct GameEventTests {
    @Test(arguments: ["e2e4", "e7e8q", "<1", "<2", "1-0:checkmate", "0-1:resignation", "1-0:time", "1/2-1/2:stalemate",
                      "1/2-1/2:repetition", "1/2-1/2:fifty", "1/2-1/2:material", "1/2-1/2:time-material",
                      "1/2-1/2:agreement", "0-1:other"])
    func everyEventReadsBackAsWritten(text: String) throws {
        #expect(try #require(GameEvent(text)).text == text)
    }

    @Test(arguments: ["", "e2", "e2e9", "e7e8k", "<", "<0", "<3", "<-1", "1-0", "1-0:", "2-0:time", "1-0:boredom", "1-0:time:x"])
    func refusesAnythingElse(text: String) {
        #expect(GameEvent(text) == nil)
    }
}
