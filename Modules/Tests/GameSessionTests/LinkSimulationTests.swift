import ChessCore
import Foundation
import Testing
@testable import GameSession

/// `MATEO_LINK_EVENINGS=200000` runs as many as Phase 5 did, `MATEO_LINK_SEED=123` one of them again.
@Suite struct LinkSimulationTests {
    private static var environment: [String: String] { ProcessInfo.processInfo.environment }
    private static var evenings: Int { environment["MATEO_LINK_EVENINGS"].flatMap(Int.init) ?? 1_000 }
    /// The first seed, so that a long run can be made in parts.
    private static var first: UInt64 { environment["MATEO_LINK_FROM"].flatMap(UInt64.init) ?? 0 }

    private struct Result: Sendable {
        var totals = LinkWorld.Totals()
        var wrong: [String: [UInt64]] = [:]
        var count = 0
    }

    private static func run(_ seeds: Range<UInt64>, sabotage: LinkWorld.Sabotage? = nil,
                            versions: (host: LinkVersion, guest: LinkVersion) = (.current, .current)) async -> Result {
        await withTaskGroup(of: Result.self) { group in
            var next = seeds.lowerBound
            let batch: UInt64 = 100
            func add() {
                guard next < seeds.upperBound else { return }
                let range = next..<min(next + batch, seeds.upperBound)
                next = range.upperBound
                group.addTask {
                    var result = Result()
                    for seed in range {
                        let world = LinkWorld(seed: seed, sabotage: sabotage, versions: versions)
                        world.play()
                        result.totals = result.totals + world.totals
                        result.count += world.wrong.isEmpty ? 0 : 1
                        for kind in world.wrong { result.wrong[kind, default: []].append(seed) }
                    }
                    return result
                }
            }
            for _ in 0..<ProcessInfo.processInfo.activeProcessorCount { add() }
            var all = Result()
            while let result = await group.next() {
                all.totals = all.totals + result.totals
                all.count += result.count
                all.wrong.merge(result.wrong) { ($0 + $1).sorted() }
                add()
            }
            return all
        }
    }

    @Test func noGameEndsWithDifferentPositionsOrClocks() async {
        if let list = Self.environment["MATEO_LINK_SEEDS"] {
            for seed in list.split(separator: ",").compactMap({ UInt64($0) }) {
                let world = LinkWorld(seed: seed)
                world.play()
                print("REPLAY \(seed) \(world.wrong.sorted())")
            }
            return
        }
        if let seed = Self.environment["MATEO_LINK_SEED"].flatMap(UInt64.init) {
            let world = LinkWorld(seed: seed)
            world.trace = []
            world.play()
            print(world.trace!.joined(separator: "\n"))
            #expect(world.wrong == [], "seed \(seed)")
            return
        }
        let result = await Self.run(Self.first..<Self.first + UInt64(Self.evenings))
        print("Link simulation: \(Self.evenings) evenings from \(Self.first), wrong \(result.count) \(result.wrong.mapValues { $0.prefix(5) })")
        print("Link simulation: \(result.totals)")
        #expect(result.wrong.isEmpty)
        #expect(result.totals.games > Self.evenings && result.totals.finished > Self.evenings / 2)
    }

    @Test(arguments: LinkWorld.Sabotage.allCases) func theChecksNoticeAMistake(sabotage: LinkWorld.Sabotage) async {
        let result = await Self.run(0..<300, sabotage: sabotage)
        print("Link simulation broken on purpose (\(sabotage)): \(result.count) of 300 wrong, \(result.wrong.keys.sorted())")
        #expect(result.count > 0)
    }

    @Test(arguments: [(LinkVersion(link: 2, lowest: 2), LinkVersion.current), (.current, LinkVersion(link: 2, lowest: 2))])
    func appsThatCannotPlayTogetherNeverDo(host: LinkVersion, guest: LinkVersion) async {
        let result = await Self.run(0..<200, versions: (host, guest))
        #expect(result.wrong.isEmpty && result.totals.refused == 200)
    }

    @Test func aNewerAppThatStillSpeaksOursPlaysLikeAnyOther() async {
        let result = await Self.run(0..<200, versions: (.current, LinkVersion(link: 7, lowest: 1)))
        #expect(result.wrong.isEmpty && result.totals.games > 200)
    }
}
