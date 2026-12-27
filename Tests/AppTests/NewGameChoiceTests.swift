import ChessCore
import Engines
import Foundation
import GameSession
import Storage
import Testing
@testable import MateoTest

@Suite struct NewGameChoiceTests {
    static func json(_ text: String) throws -> JSON { try JSON(Data(text.utf8)) }

    @Test func theFirstGameHasTheDefaults() throws {
        let choice = NewGameChoice(nil)
        #expect(choice.strength == .about(1000) && choice.side == nil && choice.clock == TimeControl("600+0"))
        #expect(choice.json(over: nil) == (try Self.json(#"{"strength": 1000, "style": "natural", "side": null, "clock": "600+0", "opening": null}"#)))
    }

    @Test func choicesComeBack() throws {
        var choice = NewGameChoice()
        choice.strength = .about(1450)
        choice.style = .tricky
        choice.opening = ["e2e4", "c7c5"].map { Move(uci: $0)! }
        choice.side = .black
        choice.clock = nil
        #expect(NewGameChoice(choice.json(over: nil)) == choice)
        choice.strength = .stockfish
        choice.clock = TimeControl("5400+30")
        #expect(NewGameChoice(choice.json(over: nil)) == choice)
    }

    @Test func whatALaterVersionAddedStays() throws {
        let old = try Self.json(#"{"strength": 1000, "style": "bold", "side": "w", "clock": null, "opening": "C50", "extra": 1}"#)
        let new = NewGameChoice(old).json(over: old)
        #expect(new == old)
        var changed = NewGameChoice(old)
        changed.style = .solid
        #expect(changed.json(over: old)["style"] == .string("solid"))
        #expect(changed.json(over: old)["opening"] == .string("C50"))
    }

    @Test func nonsenseBecomesTheDefault() throws {
        #expect(NewGameChoice(try Self.json(#"{"strength": 1012, "style": 4, "side": 3, "clock": "soon", "opening": "e2e4 e2e4"}"#)) == NewGameChoice())
    }

    @Test func theRecordNamesWhatYouChose() {
        var choice = NewGameChoice()
        choice.style = .tricky
        choice.opening = ["e2e4", "c7c5"].map { Move(uci: $0)! }
        let tricky = choice.computer(pace: .instant)
        #expect(tricky == ComputerPlayer(setting: 1022, label: 1000, style: "tricky", opening: ["e2e4", "c7c5"], pace: "instant"))
        choice.strength = .stockfish
        #expect(choice.computer(pace: .natural).isStockfish)
        #expect(NewGameChoice.Strength.all().count == 31 && NewGameChoice.Strength.all().last == .stockfish)
    }
}

@Suite struct OpeningListTests {
    static let list: OpeningList = {
        let url = Bundle.main.url(forResource: "Collection", withExtension: "sqlite")!
        return OpeningList(try! OpeningNames(contentsOf: url).all())
    }()

    @Test func familiesHoldEveryLine() {
        #expect(Self.list.families.reduce(0) { $0 + $1.lines.count } == 3865)
        #expect(Self.list.usual.count == 10)
        #expect(Self.list.families.first { $0.name == "Sicilian Defense" }?.main.moves.map(\.uci) == ["e2e4", "c7c5"])
    }

    @Test(arguments: [("italian", "Italian Game"), ("GRUNFELD", "Grünfeld Defense"), ("queen’s gambit", "Queen's Gambit"), ("najdorf sicilian", "Sicilian Defense: Najdorf Variation")])
    func theSearchFindsTheShortestLineFirst(text: String, name: String) { #expect(Self.list.search(text).first?.opening.name == name) }

    @Test func theSearchKnowsCodesAndNonsense() {
        #expect(Self.list.search("c50").allSatisfy { $0.opening.code == "C50" } && !Self.list.search("C50").isEmpty)
        #expect(Self.list.search("zzz").isEmpty && Self.list.search("  ").isEmpty)
    }

    @Test func movesReadLikeABook() {
        #expect(OpeningList.text(["e2e4", "e7e5", "g1f3"].map { Move(uci: $0)! }) == "1 e4 e5 2 Nf3")
    }

    /// Your results and your Chess.com rating move all labels (A-017). The opponent behind a label moves with them.
    @Test func labelsMoveTogether() {
        let moved = NewGameChoice.Strength.all(shift: 120)
        #expect(moved.first == .about(750) && moved.last == .stockfish)
        #expect(NewGameChoice.Strength.about(600).among(moved) == .about(750))
        #expect(NewGameChoice.Strength.about(1000).among(moved) == .about(1000) && NewGameChoice.Strength.stockfish.among(moved) == .stockfish)
        var choice = NewGameChoice()
        choice.strength = .about(1120 / 50 * 50)
        #expect(choice.computer(pace: .natural, shift: 100).setting == ComputerOpponent.setting(forLabel: 1000))
        #expect(choice.computer(pace: .natural, shift: 100).label == 1100)
    }
}
