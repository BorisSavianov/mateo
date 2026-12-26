import Foundation
@testable import Training

let day = 86_400_000
let utc = TimeZone(identifier: "UTC")!

/// An attempt as a test needs it. The local day defaults to the stamp's day in UTC.
func attempt(
    _ puzzle: String, at milliseconds: Int, solved: Bool = true, rating: Int? = 1000, deviation: Int? = 75,
    kind: Attempt.Kind = .session, on date: String? = nil, device: String = "k7q2m4xa"
) -> Attempt {
    Attempt(
        puzzle: puzzle, rating: rating, deviation: deviation, solved: solved, wrong: solved ? nil : "g5f7",
        milliseconds: 1000, kind: kind, stamp: Stamp(milliseconds, device),
        day: date.map { LocalDay($0)! } ?? LocalDay(Date(timeIntervalSince1970: Double(milliseconds) / 1000), in: utc)
    )
}

/// SplitMix64, so that a test draws the same numbers every time.
struct Seeded: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A made-up collection.
struct Collection: PuzzleSource {
    private var byRating: [Int: [String]] = [:]
    private var patterns: [String: Set<String>] = [:]
    private(set) var ratings: [String: Int] = [:]
    var dailyList: [String] = []

    init() {}

    /// `count` puzzles at `rating`, named after it.
    mutating func add(_ count: Int = 1, rated rating: Int, patterns shared: Set<String> = []) {
        for _ in 0..<count {
            let id = "\(rating)-\(byRating[rating, default: []].count)"
            byRating[rating, default: []].append(id)
            ratings[id] = rating
            patterns[id] = shared
        }
    }

    func puzzles(rated range: ClosedRange<Int>) -> [String] { range.flatMap { byRating[$0] ?? [] } }
    func patterns(of puzzle: String) -> Set<String> { patterns[puzzle] ?? [] }
    func contains(_ puzzle: String) -> Bool { ratings[puzzle] != nil }
}
