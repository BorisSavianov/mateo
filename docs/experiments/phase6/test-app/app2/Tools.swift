// Throwaway measuring app for planning only. Not the start of the real app.
import BenchEngine
import Foundation
import os
import SwiftUI

#if os(macOS)
let ownFolder = URL(fileURLWithPath: "/private/tmp/claude-501/s/138208284990/scratchpad/tests/p6/mac-files", isDirectory: true)   // never the user's own folders
#else
let ownFolder = URL.documentsDirectory
#endif
enum Out {
  static let file: FileHandle? = { let u = ownFolder.appending(path: "bench-log.txt"); if !FileManager.default.fileExists(atPath: u.path) { FileManager.default.createFile(atPath: u.path, contents: nil) }; let h = try? FileHandle(forWritingTo: u); _ = try? h?.seekToEnd(); return h }()
  static let lock = NSLock()
  static func p(_ s: String) { lock.lock(); defer { lock.unlock() }; print(s); fflush(stdout); try? file?.write(contentsOf: Data((s + "\n").utf8)) }
}
struct Use {
  var cpu = 0.0, pcpu = 0.0, joule = 0.0, pjoule = 0.0, ins = 0.0, mb = 0.0, neural = 0.0, peak = 0.0, start = 0.0, at = 0.0
  static func now() -> Use { var v = [UInt64](repeating: 0, count: 9); let ok = sfb_energy(&v, 9); if ok == 0 { Out.p("rusage refused") }
    return Use(cpu: Double(v[0]) / 1e9, pcpu: Double(v[1]) / 1e9, joule: Double(v[2]) / 1e9, pjoule: Double(v[3]) / 1e9, ins: Double(v[4]) / 1e9, mb: Double(v[5]) / 1_048_576, neural: Double(v[6]) / 1_048_576, peak: Double(v[7]) / 1_048_576, start: Double(v[8]) / 1e9, at: mono()) }
  func since(_ a: Use) -> String { let t = at - a.at, c = cpu - a.cpu; return String(format: "%.2f s, CPU %.2f s (%.0f%% of one core, %.0f%% of it on fast cores), %.2f J (fast %.2f), %.0f mW, %.2f G instructions, memory %.0f MB", t, c, 100 * c / t, c > 0 ? 100 * (pcpu - a.pcpu) / c : 0, joule - a.joule, pjoule - a.pjoule, 1000 * (joule - a.joule) / t, ins - a.ins, mb) }
}
func mono() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e9 }
func ms(_ x: Double) -> String { String(format: "%.2f ms", 1000 * x) }
func stats(_ x: [Double]) -> String { let s = x.sorted(); guard !s.isEmpty else { return "none" }; return String(format: "middle %.2f, 95 of 100 under %.2f, slowest %.2f ms (%d)", 1000 * s[s.count / 2], 1000 * s[min(s.count - 1, s.count * 95 / 100)], 1000 * s[s.count - 1], s.count) }
func path(_ n: String) -> String { Bundle.main.bundleURL.appending(path: resourcePrefix + n).path }
#if os(macOS)
let resourcePrefix = "Contents/Resources/"
#else
let resourcePrefix = ""
#endif
func heat() -> String { ["nominal", "fair", "serious", "critical"][min(3, ProcessInfo.processInfo.thermalState.rawValue)] + (ProcessInfo.processInfo.isLowPowerModeEnabled ? " + low power mode" : "") }
@MainActor func battery() -> String {
  #if os(iOS)
  UIDevice.current.isBatteryMonitoringEnabled = true; let s = UIDevice.current.batteryState; return String(format: "battery %.0f%% %@", 100 * UIDevice.current.batteryLevel, s == .unplugged ? "unplugged" : s == .charging ? "charging" : s == .full ? "full" : "unknown")
  #else
  return "Mac"
  #endif
}
func available() -> String {
  #if os(iOS)
  return String(format: "%.0f MB still allowed", Double(os_proc_available_memory()) / 1_048_576)
  #else
  return ""
  #endif
}
struct QOS { let name: String, raw: UInt32, thread: QualityOfService
  static let ui = QOS(name: "initiated", raw: 0x19, thread: .userInitiated), utility = QOS(name: "utility", raw: 0x11, thread: .utility), back = QOS(name: "background", raw: 0x09, thread: .background)
  static func named(_ s: String) -> QOS { [ui, utility, back].first { $0.name == s } ?? ui } }

final class Pool: @unchecked Sendable {
  let s: [UnsafeMutableRawPointer], qos: QOS
  init(net: UnsafeMutableRawPointer, n: Int, hash: Int = 16, lines: Int, qos: QOS) { self.qos = qos; s = (0..<n).map { _ in sfb_searcher(net, Int32(hash), Int32(lines), qos.raw) } }
  /// Works through the positions, several at a time. Blocks the caller, never the main thread.
  @discardableResult func run(_ fens: [String], nodes: UInt64, each: (@Sendable (Int, SFResult, Double) -> Void)? = nil) -> (secs: Double, nodes: Double) {
    let lock = NSLock(); nonisolated(unsafe) var next = 0; nonisolated(unsafe) var total: UInt64 = 0; let g = DispatchGroup(), t0 = mono()
    for p in s { nonisolated(unsafe) let p = p; g.enter(); let th = Thread { while true { lock.lock(); let i = next; next += 1; lock.unlock(); if i >= fens.count { break }; var r = SFResult(); let t = mono(); if sfb_run(p, fens[i], nodes, &r) == 0 { Out.p("refused \(fens[i])") }; let d = mono() - t; lock.lock(); total += r.nodes; lock.unlock(); each?(i, r, d) }; g.leave() }; th.qualityOfService = qos.thread; th.start() }
    g.wait(); return (mono() - t0, Double(total))
  }
  func stop() { for p in s { sfb_stop(p) } }
  deinit { for p in s { sfb_searcher_free(p) } }
}
struct RealGame: Decodable { let id: String, fens: [String], moves: [String], key: [Int] }
let realGames: [RealGame] = try! JSONDecoder().decode([RealGame].self, from: Data(contentsOf: URL(fileURLWithPath: path("games.json"))))
let benchFens: [String] = try! String(contentsOfFile: path("fens.txt"), encoding: .utf8).split(separator: "\n").map(String.init)
