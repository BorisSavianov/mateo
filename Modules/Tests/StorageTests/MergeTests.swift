import Foundation
@testable import Storage
import Testing

private let example = try! JSON(Data(exampleGame.utf8))

private func stamp(_ time: Int, _ device: String = "k7q2m4xa") -> JSON { .array([.int(time), .string(device)]) }
private func entry(_ value: JSON, _ time: Int, _ device: String = "k7q2m4xa") -> JSON { .array([value, stamp(time, device)]) }

extension JSON {
    /// The same object with some keys changed; nil removes one.
    func with(_ changes: [String: JSON?]) -> JSON {
        guard case .object(var object) = self else { return self }
        for (key, value) in changes { object[key] = value }
        return .object(object)
    }
}

private func game(_ log: String, played: Int = 1, _ changes: [String: JSON?] = [:]) -> JSON {
    let events = log.split(separator: " ")
    return example.with(["log": .string(log), "left": .array(events.map { _ in .int(1) }), "played": stamp(played),
                         "notes": .object(["you": entry(.string("w"), 0, "")]), "review": nil]).with(changes)
}

private func deletion(_ on: Bool, _ time: Int, seen: String? = nil) -> JSON {
    .object(["on": .bool(on), "at": stamp(time), "seen": seen.map(JSON.string) ?? .null])
}

private func join(_ mine: JSON, _ theirs: JSON) -> (result: JSON, second: JSON?) { Merge.game(mine, theirs) }

/// The test values of section 19.
@Suite struct ReferenceValueTests {
    @Test func theJSONTextAndItsFingerprint() {
        let value = JSON.object(["b": .array([.int(1), .null, .string("1/2-1/2")]), "a": .string("é \"x\"\n")])
        #expect(value.text == "{\"a\":\"é \\\"x\\\"\\n\",\"b\":[1,null,\"1/2-1/2\"]}")
        #expect(value.fingerprint == "417280aac05bebe1")
    }

    @Test func theExampleGame() throws {
        #expect(Merge.moves(example) == "03453ca016dc09bb")
        #expect(try GameRecord(example).seen == "67fb6d3c7b1c9d62")
    }

    @Test func theSecondVersionsID() {
        let theirs = example.with(["log": .string("e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g7g6"), "review": nil])
        let (result, second) = join(example, theirs)
        #expect(result == theirs)
        #expect(second?["id"]?.string == "030613d8fe9cc489a2a148a05f80526f")
        #expect(second?["of"] == example["id"])
        #expect(second?.with(["id": example["id"], "of": JSON.null]) == example)
    }
}

@Suite struct GameMergeTests {
    @Test func theLongerGameCounts() {
        let short = game("e2e4", played: 9), long = game("e2e4 e7e5", played: 2)
        for (mine, theirs) in [(short, long), (long, short)] {
            let (result, second) = join(mine, theirs)
            #expect(result["log"] == long["log"] && result["left"] == long["left"] && result["played"] == long["played"])
            #expect(second == nil)
        }
    }

    @Test func theSameMovesTakeTheClocksOfTheLaterSave() {
        let early = game("e2e4", played: 2, ["now": .array([.int(5), .int(5)])]), late = game("e2e4", played: 3, ["now": .array([.int(1), .int(2)])])
        for (mine, theirs) in [(early, late), (late, early)] {
            #expect(join(mine, theirs).result["now"] == late["now"])
        }
    }

    @Test func differentMovesKeepBoth() {
        let mine = game("e2e4 e7e5", played: 5), theirs = game("e2e4 c7c5", played: 3)
        let (result, second) = join(mine, theirs)
        #expect(result == theirs)
        #expect(second?["log"] == mine["log"] && second?["of"] == mine["id"] && second?["id"] != mine["id"])
        // The ID depends on the moves up to the difference only, so a second version keeps it while it grows.
        #expect(join(game("e2e4 e7e5 g1f3", played: 6), theirs).second?["id"] == second?["id"])
        // A second version of a second version still belongs to the first game.
        #expect(join(mine.with(["of": .string("first")]), theirs).second?["of"] == .string("first"))
    }

    @Test func aTakebackIsNotADifference() {
        let (result, second) = join(game("e2e4 e7e5 <2"), game("e2e4 e7e5"))
        #expect(result["log"] == .string("e2e4 e7e5 <2") && second == nil)
    }

    @Test func hintsAreAddedUp() {
        let mine = game("e2e4 e7e5", ["aids": .array([.int(2), .int(0)])]), theirs = game("e2e4 e7e5", ["aids": .array([.int(1), .int(2)])])
        #expect(join(mine, theirs).result["aids"] == .array([.int(0), .int(1), .int(2)]))
    }

    @Test func everyNoteStaysAndTheLaterChangeOfALineCounts() {
        let mine = game("e2e4", ["notes": .object(["l:a": entry(.string("mine"), 5), "l:b": entry(.string("mine"), 1), "l:c": entry(.string("a"), 2)])])
        let theirs = game("e2e4", ["notes": .object(["l:a": entry(.string("theirs"), 4), "l:b": entry(.string("theirs"), 3), "l:c": entry(.string("b"), 2)])])
        for (a, b) in [(mine, theirs), (theirs, mine)] {
            #expect(join(a, b).result["notes"] == .object(["l:a": entry(.string("mine"), 5), "l:b": entry(.string("theirs"), 3),
                                                          "l:c": entry(.string("b"), 2)])) // equal stamps: the larger text
        }
    }

    @Test func keysOnlyOneSideKnowsAreKept() {
        let mine = game("e2e4", ["extra": .int(1), "v": .int(2), "both": .int(1)]), theirs = game("e2e4", ["other": .int(2), "both": .int(2)])
        let result = join(mine, theirs).result
        #expect(result["extra"] == .int(1) && result["other"] == .int(2) && result["both"] == .int(2) && result["v"] == .int(2))
    }

    @Test func theFilesExtrasComeWithTheLongerLog() {
        let file = JSON.object(["text": .string("1. e4 {best}")])
        #expect(join(game("e2e4 e7e5", ["pgn": file]), game("e2e4")).result["pgn"] == file)
        #expect(join(game("e2e4", ["pgn": file]), game("e2e4 e7e5")).result["pgn"] == nil)
        // The same moves: comments are never dropped for a version without any.
        #expect(join(game("e2e4", played: 1, ["pgn": file]), game("e2e4", played: 2)).result["pgn"] == file)
    }
}

@Suite struct ReviewMergeTests {
    private func review(engine: String = "stockfish-19", size: [Int] = [300_000, 3_000_000], scores: Int = 2, key: Int = 0,
                        note: String = "a", log: String = "e2e4") -> JSON {
        .object(["moves": .string(JSON.string(log).fingerprint), "engine": .string(engine), "size": .array(size.map(JSON.int)),
                 "scores": .array(Array(repeating: .null, count: scores)),
                 "key": .object(Dictionary(uniqueKeysWithValues: (0..<key).map { ("\($0)", JSON.array([])) })), "net": .string(note)])
    }

    private func kept(_ a: JSON?, _ b: JSON?) -> JSON? {
        let one = join(game("e2e4", ["review": a]), game("e2e4", ["review": b])).result["review"]
        #expect(one == join(game("e2e4", ["review": b]), game("e2e4", ["review": a])).result["review"])
        return one
    }

    @Test func theBetterOneStays() {
        #expect(kept(review(engine: "stockfish-100"), review(engine: "stockfish-19", scores: 9)) == review(engine: "stockfish-100"))
        #expect(kept(review(size: [300_000, 4_000_000]), review(size: [900_000, 3_000_000], scores: 9)) == review(size: [300_000, 4_000_000]))
        #expect(kept(review(size: [400_000, 3_000_000]), review(scores: 9)) == review(size: [400_000, 3_000_000]))
        #expect(kept(review(scores: 3, key: 1), review(scores: 3)) == review(scores: 3, key: 1))
        let a = review(note: "a"), b = review(note: "b")
        #expect(kept(a, b) == (a.fingerprint > b.fingerprint ? a : b))
        #expect(kept(review(), nil) == review())
    }

    @Test func aReviewOfOtherMovesIsDropped() {
        #expect(join(game("e2e4 e7e5", ["review": review()]), game("e2e4")).result["review"] == nil)
        #expect(join(game("e2e4", ["review": review(log: "d2d4")]), game("e2e4")).result["review"] == nil)
    }
}

@Suite struct DeletionMergeTests {
    private let alive = game("e2e4", ["del": deletion(false, 0)])
    private var seen: String { try! GameRecord(alive).seen }

    private func del(_ mine: JSON, _ theirs: JSON) -> JSON? {
        let one = join(mine, theirs).result["del"]
        #expect(one == join(theirs, mine).result["del"])
        return one
    }

    @Test func aDeletionThatSawEverythingStays() {
        let gone = alive.with(["del": deletion(true, 5, seen: seen)])
        #expect(del(gone, alive) == deletion(true, 5, seen: seen))
    }

    @Test func aDeletionThatMissedAChangeIsUndone() {
        let gone = alive.with(["del": deletion(true, 5, seen: seen)])
        let played = game("e2e4 e7e5", ["del": deletion(false, 0)])
        #expect(del(gone, played) == deletion(false, 0))
    }

    @Test func broughtBackLaterStaysBack() {
        let gone = alive.with(["del": deletion(true, 5, seen: seen)])
        let back = alive.with(["del": deletion(false, 7)])
        #expect(del(gone, back) == deletion(false, 7))
    }

    @Test func deletedOnBothSidesRemembersTheMergedGame() {
        let noted = alive.with(["notes": .object(["l:a": entry(.int(1), 3)])])
        let merged = try! GameRecord(join(noted.with(["del": deletion(true, 5, seen: "x")]), alive.with(["del": deletion(true, 9, seen: "y")])).result)
        #expect(merged.json["del"] == deletion(true, 9, seen: merged.seen))
    }

    @Test func theLaterOfTwoUndoneDeletionsCounts() {
        #expect(del(alive.with(["del": deletion(false, 3)]), alive) == deletion(false, 3))
    }
}

@Suite struct EmptiedMergeTests {
    private let alive = game("e2e4", ["del": deletion(false, 0)])
    private func emptied(_ time: Int, of seen: String) -> JSON {
        .object(["v": .int(1), "id": example["id"]!, "of": .null, "gone": .bool(true), "del": deletion(true, time, seen: seen)])
    }

    @Test func theEmptiedOneStaysIfNothingWasUnseen() {
        let dead = emptied(5, of: try! GameRecord(alive).seen)
        for (a, b) in [(alive, dead), (dead, alive)] { #expect(join(a, b).result == dead) }
    }

    @Test func aChangeItNeverSawBringsTheGameBack() {
        let dead = emptied(5, of: try! GameRecord(alive).seen)
        let played = game("e2e4 e7e5", ["del": deletion(false, 0)])
        let back = alive.with(["del": deletion(false, 9)])
        for living in [played, back] {
            #expect(join(living, dead).result == living)
            #expect(join(dead, living).result == living)
            #expect(join(living, dead).second == nil)
        }
    }

    @Test func oftwoEmptiedTheLaterDeletionCounts() {
        let a = emptied(5, of: "a"), b = emptied(6, of: "b")
        #expect(join(a, b).result == b && join(b, a).result == b)
    }
}

@Suite struct TableMergeTests {
    private func table(_ e: [String: JSON], _ more: [String: JSON] = [:]) -> JSON {
        JSON.object(["v": .int(1), "e": .object(e)]).with(more.mapValues { $0 })
    }

    @Test func settingsAndDaysKeepEveryEntry() {
        let mine = table(["resigns": entry(.bool(true), 5), "pace": entry(.string("instant"), 1)], ["mine": .int(1), "v": .int(2)])
        let theirs = table(["pace": entry(.string("natural"), 2), "new": entry(.int(1), 1)], ["theirs": .int(2)])
        let result = Merge.table(mine, theirs)
        #expect(result["e"] == .object(["resigns": entry(.bool(true), 5), "pace": entry(.string("natural"), 2), "new": entry(.int(1), 1)]))
        #expect(result["mine"] == .int(1) && result["theirs"] == .int(2) && result["v"] == .int(2))
    }

    @Test func theExampleSettingsMergeWithThemselves() throws {
        let settings = try JSON(Data(#"{"v":1,"e":{"resigns":[true,[1799165930000,"k7q2m4xa"]]}}"#.utf8))
        #expect(Merge.table(settings, settings) == settings)
    }
}
