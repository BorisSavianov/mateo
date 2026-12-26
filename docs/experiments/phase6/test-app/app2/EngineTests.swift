import BenchEngine
import Foundation

let netPath = path("nn-1a298aa575a0.nnue")
func openNet(_ quiet: Bool = false) -> UnsafeMutableRawPointer { let a = Use.now(); let n = sfb_net(netPath)!; if !quiet { let b = Use.now(); Out.p(String(format: "R|net|ready in %.3f s, memory %.0f -> %.0f MB, highest so far %.0f MB, %@", b.at - a.at, a.mb, b.mb, b.peak, available())) }; return n }

func testHash() { var hex = [CChar](repeating: 0, count: 65); for k in 1...3 { let t = sfb_hash(netPath, &hex); Out.p(String(format: "R|hash|run %d: %.3f s, ", k, t) + String(cString: hex).prefix(12)) } }

/// Speed and energy of fixed work, by number of searches side by side and priority.
func testEngine(_ ns: [Int], _ qs: [String], fens count: Int, nodes: UInt64) {
  let net = openNet(); let f = Array(benchFens.prefix(count))
  for q in qs { for n in ns { let p = Pool(net: net, n: n, lines: 1, qos: .named(q)); _ = p.run(Array(f.prefix(n)), nodes: 30_000); let a = Use.now(); let r = p.run(f, nodes: nodes); let b = Use.now(); let j = b.joule - a.joule, c = b.cpu - a.cpu
    Out.p(String(format: "R|engine|%@|%d searches|%.2f M positions a second, %.2f M for each search|%.2f J for each million, %.2f W|%.0f%% on fast cores|%.0f MB|%@", q, n, r.nodes / r.secs / 1e6, r.nodes / r.secs / 1e6 / Double(n), j / (r.nodes / 1e6), j / r.secs, 100 * (b.pcpu - a.pcpu) / max(c, 1e-9), b.mb, heat())) } }
  sfb_net_free(net)
}
/// A whole review: every position with two lines, then the key moments with three lines.
func review(_ net: UnsafeMutableRawPointer, _ g: RealGame, n: Int, q: QOS, first: UInt64, second: UInt64, note: String = "") -> (Double, Double) {
  let p1 = Pool(net: net, n: n, lines: 2, qos: q), p2 = Pool(net: net, n: n, lines: 3, qos: q); let a = Use.now(); nonisolated(unsafe) var firstAt = 0.0; let lock = NSLock()
  let r1 = p1.run(g.fens, nodes: first) { _, _, _ in lock.lock(); if firstAt == 0 { firstAt = mono() - a.at }; lock.unlock() }; let m = Use.now(); let r2 = p2.run(g.key.map { g.fens[$0] }, nodes: second); let b = Use.now()
  Out.p(String(format: "R|review|%@|%d searches|%dk + %dk|%d positions, %d key|first pass %.2f s, second %.2f s, together %.2f s|first result after %.2f s|%.2f J (first pass %.2f), %.2f W|%.0f%% on fast cores|%.0f MB|%@ %@", q.name, n, first / 1000, second / 1000, g.fens.count, g.key.count, r1.secs, r2.secs, b.at - a.at, firstAt, b.joule - a.joule, m.joule - a.joule, (b.joule - a.joule) / (b.at - a.at), 100 * (b.pcpu - a.pcpu) / (b.cpu - a.cpu), b.mb, heat(), note)); return (b.at - a.at, b.joule - a.joule)
}
func testReview(_ configs: [(Int, String, UInt64, UInt64)]) { let net = openNet(); for c in configs { _ = review(net, realGames[0], n: c.0, q: .named(c.1), first: c.2, second: c.3) }; sfb_net_free(net) }
func testStop() { let net = openNet(true); let p = Pool(net: net, n: 1, lines: 1, qos: .ui); var t: [Double] = []
  for i in 0..<20 { let done = DispatchSemaphore(value: 0); let th = Thread { var r = SFResult(); _ = sfb_run(p.s[0], benchFens[i], 0, &r); done.signal() }; th.qualityOfService = .userInitiated; th.start(); Thread.sleep(forTimeInterval: 0.05); let a = mono(); p.stop(); done.wait(); t.append(mono() - a) }
  Out.p("R|stop|\(stats(t))"); sfb_net_free(net) }
/// The answers people wait for: a hint, a draw offer, Stockfish's own move.
func testWaits() { let net = openNet(true); let mid = Array(realGames[0].fens.dropFirst(10).prefix(30)); let p = Pool(net: net, n: 1, lines: 1, qos: .ui)
  for (name, n) in [("draw answer or resign check", UInt64(150_000)), ("hint", 300_000), ("Stockfish as opponent", 3_000_000)] { nonisolated(unsafe) var t: [Double] = []; _ = p.run(n > 1_000_000 ? Array(mid.prefix(8)) : mid, nodes: n) { _, _, d in t.append(d) }; Out.p("R|wait|\(name)|\(stats(t))") }
  let few = Pool(net: net, n: 2, hash: 1, lines: 1, qos: .ui); nonisolated(unsafe) var t: [Double] = []; for k in 0..<10 { let a = mono(); few.run(Array(repeating: mid[k], count: 16), nodes: 4_000); t.append(mono() - a) }; Out.p("R|wait|tricky style, 16 looks of 4,000|\(stats(t))"); sfb_net_free(net) }
func testMemory() async {
  func say(_ s: String) { let u = Use.now(); Out.p(String(format: "R|memory|%@|%.0f MB (Neural Engine %.0f), highest %.0f|%@", s, u.mb, u.neural, u.peak, available())) }
  say("start"); var m: Maia? = await Maia("23m", "ne", quiet: true); _ = await m!.once(0); say("Maia-3 23M ready"); var net: UnsafeMutableRawPointer? = openNet(true); say("plus Stockfish's network"); var p: Pool? = Pool(net: net!, n: 1, lines: 1, qos: .ui); p!.run(Array(benchFens.prefix(4)), nodes: 300_000); say("plus one search, 16 MB table"); p = nil
  for n in [2, 4, 6] { p = Pool(net: net!, n: n, lines: 2, qos: .ui); p!.run(Array(benchFens.prefix(12)), nodes: 300_000); say("plus \(n) searches"); p = nil }
  say("searches closed"); sfb_net_free(net!); net = nil; say("network closed"); malloc_zone_pressure_relief(nil, 0); say("handed back"); try? await Task.sleep(for: .seconds(3)); say("3 s later"); m = nil; say("Maia-3 closed"); try? await Task.sleep(for: .seconds(2)); say("2 s later")
  net = openNet(true); p = Pool(net: net!, n: 4, lines: 2, qos: .ui); p!.run(Array(benchFens.prefix(8)), nodes: 100_000); say("Stockfish again, 4 searches"); p = nil; sfb_net_free(net!); malloc_zone_pressure_relief(nil, 0); say("closed again")
}
