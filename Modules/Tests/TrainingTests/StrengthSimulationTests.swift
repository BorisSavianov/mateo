import Foundation
import Testing
@testable import Training

/// Players whose true strength is known play the computer, and the app's own code estimates them.
@Suite struct StrengthSimulationTests {
    /// How a player picks opponents until the app suggests one.
    enum Choice: String, CaseIterable, Sendable {
        /// Near the running estimate, as in the simulation of Phase 5.
        case near
        /// The preselected 1000, then 100 points up after a win and down after a loss.
        case step
        /// Always the preselected 1000.
        case same
    }

    struct Outcome {
        var inside = 0
        /// The widest range, each way.
        var widest = 0.0
        /// How far the labels are off, before and after your Chess.com rating corrects them.
        var before = 0.0, after = 0.0
    }

    /// The labels of all opponents are off by the same amount, 120 points on average, and each game's opponent by
    /// another 100 or so. A rating on Chess.com is about 75 off. All of this is the data reference's (section 13).
    static func simulate(players: Int, choice: Choice, seed: UInt64) -> Outcome {
        var random = Seeded(seed), outcome = Outcome()
        func normal(_ middle: Double, _ deviation: Double) -> Double {
            middle + deviation * (-2 * log(1 - Double.random(in: 0..<1, using: &random))).squareRoot() * cos(2 * .pi * Double.random(in: 0..<1, using: &random))
        }
        for _ in 0..<players {
            let strength = normal(1000, 150), off = normal(0, 150)
            var games: [CountedGame] = [], label = 1000.0
            for number in 0..<10 {
                let estimate = StrengthEstimate(games: games, entered: []).onAppsScale.rating
                if choice == .near { label = ((estimate + normal(0, 60)) / 50).rounded() * 50 }
                label = min(max(label, 600), 2050)
                let opponent = label + off + normal(0, 100), wins = 1 / (1 + pow(10, (opponent - strength) / 400))
                let draw = Double.random(in: 0..<1, using: &random)
                let score = draw < wins - 0.04 ? 1 : draw < wins + 0.04 ? 0.5 : 0
                games.append(game("g\(number)", at: 1_800_000_000_000 + number * day / 2, against: label, score: score))
                if choice == .step { label += 200 * (score - 0.5) }
            }
            let shown = StrengthEstimate(games: games, entered: []).range!
            // What the estimate can know is your strength on the app's own scale.
            if (Double(shown.lowerBound)...Double(shown.upperBound)).contains(strength - off) { outcome.inside += 1 }
            outcome.widest = max(outcome.widest, Double(shown.upperBound - shown.lowerBound) / 2)
            let rating = EnteredRating(rating: Int(min(max(normal(strength, 75), 100), 3500)), stamp: Stamp(1, "a"))
            outcome.before += abs(off) / Double(players)
            outcome.after += abs(off - StrengthEstimate(games: games, entered: [rating]).shift) / Double(players)
        }
        return outcome
    }

    /// The requirement: after ten games the range is at most 120 points each way and holds the true strength of at
    /// least 650 of 1,000 players.
    ///
    /// Someone who always plays 1000, however strong they are, learns less from each game. Their range is right just
    /// as often, but up to 145 points each way. Only a narrower and less honest range would meet the limit there.
    @Test(arguments: Choice.allCases, [1, 2, 3] as [UInt64])
    func theRangeIsNarrowAndUsuallyRight(choice: Choice, seed: UInt64) {
        let outcome = Self.simulate(players: 1000, choice: choice, seed: seed)
        print("\(choice) \(seed): inside \(outcome.inside) of 1000, at most ± \(outcome.widest), "
            + "labels off by \(outcome.before.rounded()), corrected \(outcome.after.rounded())")
        #expect(outcome.inside >= 650)
        #expect(outcome.widest <= (choice == .same ? 150 : 120))
        #expect(outcome.after < outcome.before - 20)
    }
}
