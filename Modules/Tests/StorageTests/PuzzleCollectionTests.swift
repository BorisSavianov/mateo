import Foundation
import Storage
import Testing

@Suite struct PuzzleCollectionTests {
    static let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../..")
    /// 120 puzzles, 12 of them daily (Scripts/make-test-puzzles.py).
    static let collection = try! PuzzleCollection(contentsOf: root.appending(path: "Tests/Fixtures/TestCollection.sqlite"))

    @Test func aPuzzleWithItsPatterns() throws {
        let puzzle = try #require(try Self.collection.puzzle("t0001"))
        #expect(puzzle.rating == 610 && puzzle.deviation == 76 && puzzle.patterns == ["pin"]) // mate in two is no pattern
        #expect(puzzle.moves == "c5e7 h5h8 e7f8 h8f8")
        #expect(try Self.collection.puzzle("nothing") == nil)
    }

    @Test func byRating() throws {
        #expect(try Self.collection.puzzles(rated: 600...630) == ["t0000", "t0001", "t0002", "t0003"])
        #expect(try Self.collection.puzzles(rated: 0...4000).count == 120)
    }

    @Test func byThemeAndRating() throws {
        let found = try Self.collection.puzzles(themed: "fork", rated: 600...1000)
        #expect(!found.isEmpty)
        for id in found {
            let puzzle = try #require(try Self.collection.puzzle(id))
            #expect((600...1000).contains(puzzle.rating) && puzzle.patterns.contains("fork"))
        }
        #expect(try Self.collection.puzzles(themed: "nothing", rated: 0...4000).isEmpty)
    }

    @Test func theDailyOnesHaveAnOrderWithoutTheSamePatternTwice() throws {
        let list = Self.collection.dailyList
        #expect(list.count == 12 && Set(list).count == 12)
        for (one, next) in zip(list, list.dropFirst()) {
            #expect(try Set(Self.collection.patterns(of: one)).isDisjoint(with: Self.collection.patterns(of: next)))
        }
        for id in list { #expect((1000...1500).contains(try #require(try Self.collection.puzzle(id)).rating)) }
    }

    @Test func theAppsOwnFileMayHaveNone() throws {
        let own = try PuzzleCollection(contentsOf: Self.root.appending(path: "App/Collection.sqlite"))
        #expect(own.isEmpty == (try own.puzzles(rated: 0...4000).isEmpty))
        if own.isEmpty { #expect(own.dailyList.isEmpty) }
    }
}
