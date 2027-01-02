import Foundation
import Storage
import Testing
import Training

/// GitHub's shared machine is slower than any Mac the limits were set for, so they're checked on real ones.
let isSharedMachine = ProcessInfo.processInfo.environment["CI"] != nil

/// The puzzles that are in the app, all of them (roadmap, milestone 9).
@Suite struct WholeCollectionTests {
    static let collection = try! PuzzleCollection(contentsOf: URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../../App/Collection.sqlite"))

    private struct Source: PuzzleSource {
        let collection: PuzzleCollection
        var dailyList: [String] { collection.dailyList }
        func puzzles(rated ratings: ClosedRange<Int>) throws -> [String] { try collection.puzzles(rated: ratings) }
        func patterns(of puzzle: String) throws -> Set<String> { Set(try collection.patterns(of: puzzle)) }
        func contains(_ puzzle: String) throws -> Bool { try collection.puzzle(puzzle) != nil }
    }

    /// Each is played as you would, with the app's own rules. In Debug every fiftieth, because that takes far longer.
    @Test func everySolutionCanBePlayed() async throws {
        #if DEBUG
        let every = 50
        #else
        let every = 1
        #endif
        let all = try Self.collection.puzzles(rated: 0...4000)
        #expect(all.count == 150_000)
        let parts = 8
        let bad = try await withThrowingTaskGroup(of: [String].self) { group in
            for part in 0..<parts {
                group.addTask {
                    try stride(from: part * every, to: all.count, by: parts * every).compactMap { index in
                        let puzzle = try #require(try Self.collection.puzzle(all[index]))
                        guard var solving = try? PuzzleSolving(fen: puzzle.fen, line: puzzle.moves, opponentMovesFirst: true) else { return puzzle.id }
                        let yours = puzzle.moves.split(separator: " ").enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)
                        for (number, word) in yours.enumerated() {
                            guard let move = solving.position.legalMoves().first(where: { $0.uci == word }) else { return puzzle.id }
                            switch solving.play(move) {
                            case .right where number < yours.count - 1: break
                            case .solved where number == yours.count - 1: break
                            default: return puzzle.id
                            }
                        }
                        return solving.verdict?.solved == true ? nil : puzzle.id
                    }
                }
            }
            return try await group.reduce(into: []) { $0 += $1 }
        }
        #expect(bad.isEmpty, "\(bad.count), such as \(bad.prefix(5))")
    }

    /// The list can never change after 1.0, so it has to be right: 2,000 different ones, none like the one before.
    @Test func theDailyPuzzles() throws {
        let list = Self.collection.dailyList
        #expect(list.count == 2000 && Set(list).count == 2000)
        for id in list { #expect((1000...1500).contains(try #require(try Self.collection.puzzle(id)).rating)) }
        // Round again after the last one, too.
        for (one, next) in zip(list, list.dropFirst() + list.prefix(1)) {
            #expect(try Set(Self.collection.patterns(of: one)).isDisjoint(with: Self.collection.patterns(of: next)), "\(one) and \(next)")
        }
    }

    /// Wherever your rating is, the next ten are found well within the limit of 0.2 s.
    @Test func theNextTenAreQuicklyFound() throws {
        let source = Source(collection: Self.collection)
        var random = SystemRandomNumberGenerator(), slowest = Duration.zero
        for rating in stride(from: 400.0, through: 3000, by: 100) {
            var ten: [String] = []
            slowest = max(slowest, try ContinuousClock().measure { ten = try PuzzleChoice.nextTen(rating: rating, tried: [], from: source, using: &random) })
            #expect(Set(ten).count == 10)
        }
        print("next ten: slowest \(slowest)")
        #expect(isSharedMachine || slowest < .milliseconds(200))
    }
}
