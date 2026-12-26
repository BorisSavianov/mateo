import ChessCore
import Foundation
import GameSession
import Storage
import Testing
@testable import MateoTest

@Suite struct NewGameChoiceTests {
    static func json(_ text: String) throws -> JSON { try JSON(Data(text.utf8)) }

    @Test func theFirstGameHasTheDefaults() throws {
        let choice = NewGameChoice(nil)
        #expect(choice.strength == 1000 && choice.side == nil && choice.clock == TimeControl("600+0"))
        #expect(choice.json(over: nil) == (try Self.json(#"{"strength": 1000, "style": "natural", "side": null, "clock": "600+0", "opening": null}"#)))
    }

    @Test func choicesComeBack() throws {
        var choice = NewGameChoice()
        choice.strength = 1450
        choice.side = .black
        choice.clock = nil
        #expect(NewGameChoice(choice.json(over: nil)) == choice)
        choice.clock = TimeControl("5400+30")
        #expect(NewGameChoice(choice.json(over: nil)) == choice)
    }

    @Test func whatALaterVersionAddedStays() throws {
        let old = try Self.json(#"{"strength": 1000, "style": "bold", "side": "w", "clock": null, "opening": "C50", "extra": 1}"#)
        let new = NewGameChoice(old).json(over: old)
        #expect(new == old)
    }

    @Test func nonsenseBecomesTheDefault() throws {
        #expect(NewGameChoice(try Self.json(#"{"strength": "stockfish", "side": 3, "clock": "soon"}"#)) == NewGameChoice())
    }
}
