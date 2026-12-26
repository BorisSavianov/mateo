import BenchEngine
import SwiftUI
#if os(macOS)
import AppKit
#endif

let arguments = ProcessInfo.processInfo.arguments
func option(_ n: String) -> String? { guard let i = arguments.firstIndex(of: "-" + n), i + 1 < arguments.count else { return nil }; return arguments[i + 1] }
@main struct BenchApp: App {
  @State var play = Play(); @State var frames = Frames(); let mode = option("t") ?? "hello"
  static let entered = mono()
  init() { _ = BenchApp.entered; if (option("t") ?? "").hasPrefix("launch") { Launch.before() }; Art.load(Int(option("art") ?? "160")!) }
  var body: some Scene { let w = WindowGroup { Screen(play: play, mode: mode.contains("review") || mode.contains("graph") ? "review" : "play", touched: { v in Drag.touched(v, frames) }).onAppear { frames.first = { if mode.hasPrefix("launch") { Launch.first() } }; frames.start() }.task { await run() } }
    #if os(macOS)
    return w.defaultSize(width: 520, height: 900)
    #else
    return w
    #endif
  }
  @MainActor func slides(_ seconds: Double, _ label: String, every: Double = 0.6) async { let g = realGames[0].moves; play.reset(); try? await Task.sleep(for: .seconds(0.5)); frames.start(); let a = Use.now(), end = mono() + seconds; var i = 0; while mono() < end { if i >= g.count { i = 0; play.reset() }; play.move(g[i]); i += 1; try? await Task.sleep(for: .seconds(every)) }; frames.report(label, a) }
  @MainActor func drags(_ seconds: Double, _ label: String) async { play.reset(); try? await Task.sleep(for: .seconds(0.5)); let t0 = mono(); play.held = 1; let side = 390.0; frames.start(); frames.each = { let t = mono() - t0; play.at = CGPoint(x: side / 2 + side * 0.42 * sin(t * 2.1), y: side / 2 + side * 0.42 * cos(t * 1.3)) }; let a = Use.now(); try? await Task.sleep(for: .seconds(seconds)); frames.report(label, a); frames.each = nil; play.held = nil }
  @MainActor func run() async {
    #if os(iOS)
    UIApplication.shared.isIdleTimerDisabled = true
    #else
    NSApp.activate()
    #endif
    if mode.hasPrefix("launch") { return }
    if mode == "hello" { play.note = "Measuring app. Nothing to do here."; return }
    try? await Task.sleep(for: .seconds(1)); Out.p("BEGIN \(mode) \(Date.now.formatted(.iso8601)) \(ProcessInfo.processInfo.operatingSystemVersionString) \(heat()) \(battery()) \(available())"); play.note = "Measuring: \(mode)"
    let k = option("k") ?? "", ints = { (s: String) in s.split(separator: ",").compactMap { Int($0) } }
    switch mode {
    case "engine": let ns = ints(option("n") ?? "1,2,4"), qs = (option("q") ?? "initiated").split(separator: ",").map(String.init), c = Int(option("count") ?? "24")!; await off { testHash(); testEngine(ns, qs, fens: c, nodes: UInt64(option("nodes") ?? "300000")!) }
    case "review-speed": let ns = ints(option("n") ?? "4"), qs = (option("q") ?? "initiated").split(separator: ",").map(String.init), z = ints(option("size") ?? "300000,3000000"); await off { testReview(qs.flatMap { q in ns.map { ($0, q, UInt64(z[0]), UInt64(z[1])) } }) }
    case "waits": await off { testStop(); testWaits() }
    case "maia": for z in (option("z") ?? "23m").split(separator: ",") { for u in (option("u") ?? "ne").split(separator: ",") { await testMaia(String(z), String(u)) } }
    case "memory": await testMemory()
    case "db": let n = Int(option("n") ?? "5000")!; await off { do { try testDB(n) } catch { Out.p("db failed \(error)") } }
    case "board": await slides(12, "moves sliding"); await drags(10, "a piece moving with every refresh")
    case "board-review": // the review's own screen while the engine works
      let q = QOS.named(option("q") ?? "utility"), n = Int(option("n") ?? "4")!; let net = openNet(); let pool = Pool(net: net, n: n, lines: 2, qos: q); nonisolated(unsafe) var stop = false; let f = realGames[0].fens
      let th = Thread { while !stop { pool.run(f, nodes: 300_000) { i, r, _ in let v = 50 + 50 * (2 / (1 + exp(-0.00368208 * Double(max(-1000, min(1000, r.score * (i % 2 == 0 ? 1 : -1)))))) - 1); Task { @MainActor in if play.graph.count > 80 { play.graph = [50] }; play.graph.append(v) } } } }; th.qualityOfService = q.thread; th.start()
      await slides(12, "moves sliding, \(n) searches at \(q.name), graph growing"); await drags(10, "a piece moving, \(n) searches at \(q.name), graph growing"); stop = true; pool.stop()
    case "graph": play.graph = [50]; try? await Task.sleep(for: .seconds(0.5)); frames.start(); let a = Use.now(); for i in 0..<240 { if play.graph.count > 80 { play.graph = [50] }; play.graph.append(50 + 40 * sin(Double(i) / 7)); try? await Task.sleep(for: .milliseconds(50)) }; frames.report("graph growing 20 times a second", a)
    case "idle": frames.stop(); try? await Task.sleep(for: .seconds(2)); var a = Use.now(); try? await Task.sleep(for: .seconds(15)); Out.p("R|idle|board, nothing running|\(Use.now().since(a))")
      a = Use.now(); for i in 0..<15 { play.clockA = String(format: "9:%02d", 59 - i); try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(100)) }; Out.p("R|idle|board and a clock that shows seconds|\(Use.now().since(a))")
      a = Use.now(); for i in 0..<150 { play.clockA = String(format: "0:%04.1f", 15 - Double(i) / 10); try? await Task.sleep(for: .milliseconds(100)) }; Out.p("R|idle|board and a clock that shows tenths|\(Use.now().since(a))")
    case "drag": play.note = "Please drag pieces around the board, slowly and quickly, until this text changes (25 seconds)."; Drag.on = true; try? await Task.sleep(for: .seconds(25)); Drag.on = false; Drag.report(); play.note = "Thank you, done."
    case "soak": await soak(Double(option("minutes") ?? "6")!, Int(option("n") ?? "4")!, .named(option("q") ?? "initiated"))
    case "play": await playing(Double(option("minutes") ?? "5")!)
    case "still": play.note = "Measuring a still screen"; frames.stop(); let a = Use.now(); Out.p("R|still|start|\(battery())"); let m = Double(option("minutes") ?? "5")!; for _ in 0..<Int(m * 2) { try? await Task.sleep(for: .seconds(30)); Out.p("R|still|\(battery()) \(heat())|\(Use.now().since(a))") }
    case "link": await linkTest(k)
    default: Out.p("unknown test \(mode)")
    }
    Out.p("END \(mode) \(heat()) \(battery())"); play.note = "Finished: \(mode)"; if option("stay") == nil { try? await Task.sleep(for: .seconds(0.3)); exit(0) }
  }
  func off(_ f: @escaping @Sendable () -> Void) async { await withCheckedContinuation { c in let t = Thread { f(); c.resume() }; t.qualityOfService = .userInitiated; t.stackSize = 8 << 20; t.start() } }
  @MainActor func soak(_ minutes: Double, _ n: Int, _ q: QOS) async { frames.stop(); let a = Use.now(), end = mono() + minutes * 60; Out.p("R|soak|start|\(battery()) \(heat())"); let g = realGames[0]
    #if os(macOS)
    var act: NSObjectProtocol? = nil; if option("activity") == "yes" { act = ProcessInfo.processInfo.beginActivity(options: [.userInitiated], reason: "review") }; if option("hide") == "yes" { NSApp.hide(nil); try? await Task.sleep(for: .seconds(1)); Out.p("R|soak|hidden \(NSApp.isHidden), active \(NSApp.isActive)") }
#endif
    let mm: Maia? = option("maia") == "yes" ? await Maia("23m", "ne") : nil
    let net = openNet(); nonisolated(unsafe) let nn = net; var lap = 0; while mono() < end { lap += 1; if let mm { var x: [Double] = []; for i in 0..<81 { let t = mono(); _ = await mm.once(i); x.append(mono() - t) }; Out.p(String(format: "R|soak|Maia-3 for 81 positions %.2f s|", x.reduce(0, +)) + stats(x)) }; await off { _ = review(nn, g, n: n, q: q, first: 300_000, second: 3_000_000, note: "lap") }; Out.p(String(format: "R|soak|lap %d at %.0f s|", lap, mono() - a.at) + "\(battery()) \(heat())") }; 
#if os(macOS)
    if let act { ProcessInfo.processInfo.endActivity(act) }
#endif
    Out.p("R|soak|whole run|\(Use.now().since(a))|\(battery())") }
  @MainActor func playing(_ minutes: Double) async { frames.stop(); let m = await Maia("23m", "ne"); let a = Use.now(), end = mono() + minutes * 60; Out.p("R|play|start|\(battery()) \(heat())"); let g = realGames[0].moves; var i = 0, s = 0; while mono() < end { if s % 5 == 0 { if i >= g.count { i = 0; play.reset() }; _ = await m.once(i % 400); play.move(g[i]); i += 1 }; s += 1; play.clockA = String(format: "%d:%02d", 9 - (s / 60) % 10, 59 - s % 60); try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(100)); if s % 60 == 0 { Out.p("R|play|\(s) s|\(battery()) \(heat())|\(Use.now().since(a))") } }; Out.p("R|play|whole run, a move every 5 s|\(Use.now().since(a))|\(battery())") }
}
@MainActor enum Launch {
  static var pool: Any?, rows = 0, dbTime = 0.0
  static func before() { if arguments.contains("-db") { let t = mono(); let d = try! openDB(dbURL(Int(option("db")!)!)); rows = try! d.read { try Row50.fetchAll($0, sql: listSQL).count }; pool = d; dbTime = mono() - t } }
  static func first() { let u = Use.now(), t = mono(); Out.p(String(format: "R|launch|first frame %.0f ms after the process started (%.0f ms until our code ran)|database %.1f ms, %d rows|CPU %.0f ms, %.0f MB", 1000 * (t - u.start), 1000 * (BenchApp.entered - u.start), 1000 * dbTime, rows, 1000 * u.cpu, u.mb))
    Task { let t = mono(); let m = await Maia(option("z") ?? "23m", "ne", quiet: true); let a = mono(); _ = await m.once(0); let b = mono(); Out.p(String(format: "R|launch|Maia-3 ready %.0f ms after the first frame, first answer %.0f ms later", 1000 * (a - t), 1000 * (b - a)))
      let n = await Task.detached { () -> Double in let t = mono(); let n = openNet(true); let p = Pool(net: n, n: 1, lines: 1, qos: .ui); p.run(Array(benchFens.prefix(1)), nodes: 1000); return mono() - t }.value; Out.p(String(format: "R|launch|Stockfish ready in %.0f ms|%.0f MB", 1000 * n, Use.now().mb)); try? await Task.sleep(for: .seconds(0.3)); exit(0) } }
}
@MainActor enum Drag { static var on = false, handler: [Double] = [], shown: [Double] = []
  static func touched(_ v: DragGesture.Value, _ f: Frames) { guard on else { return }; let up = CACurrentMediaTime() - v.time.timeIntervalSinceReferenceDate, late = abs(up) < 60 ? up : Date().timeIntervalSince(v.time); handler.append(late); let seen = f.target; shown.append(late + max(0, seen - CACurrentMediaTime()) + f.period) }
  static func report() { Out.p("R|drag|from the touch to our code|\(stats(handler))"); Out.p("R|drag|from the touch to the next frame, estimated|\(stats(shown))") } }
