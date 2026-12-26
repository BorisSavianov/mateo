import CoreML
import Foundation
import GRDB

func floats(_ p: String) -> [Float] { let d = try! Data(contentsOf: URL(fileURLWithPath: p)); return d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) } }
final class Maia: @unchecked Sendable {
  let model: MLModel, board: MLMultiArray, me: MLMultiArray, op: MLMultiArray; let tok = floats(path("tokens.bin")), elo = floats(path("elos.bin")); let size: String
  init(_ size: String, _ units: String, quiet: Bool = false) async {
    self.size = size; let c = MLModelConfiguration(); c.computeUnits = ["cpu": .cpuOnly, "ne": .cpuAndNeuralEngine, "all": .all, "gpu": .cpuAndGPU][units]!; let a = Use.now()
    model = try! await MLModel.load(contentsOf: URL(fileURLWithPath: path("maia3-\(size)-fp16.mlmodelc")), configuration: c); let b = Use.now()
    if !quiet { Out.p(String(format: "R|maia load|%@ on %@|%.3f s|memory %.0f -> %.0f MB, Neural Engine %.0f MB", size, units, b.at - a.at, a.mb, b.mb, b.neural)) }
    board = try! MLMultiArray(shape: [1, 64, 96], dataType: .float16); me = try! MLMultiArray(shape: [1], dataType: .float32); op = try! MLMultiArray(shape: [1], dataType: .float32)
  }
  func once(_ i: Int) async -> [Float] {
    board.withUnsafeMutableBufferPointer(ofType: Float16.self) { b, _ in for j in 0..<6144 { b[j] = Float16(tok[i * 6144 + j]) } }; me[0] = NSNumber(value: elo[2 * i]); op[0] = NSNumber(value: elo[2 * i + 1])
    let o = try! await model.prediction(from: try! MLDictionaryFeatureProvider(dictionary: ["board": board, "player": me, "opponent": op])); return o.featureValue(for: "moves")!.multiArrayValue!.withUnsafeBufferPointer(ofType: Float.self) { Array($0) }
  }
}
func testMaia(_ size: String, _ units: String) async {
  let m = await Maia(size, units); let ref = floats(path("ref-\(size)-moves.bin")), legal = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: path("legal.bin")))); let n = m.elo.count / 2; var t = mono(); _ = await m.once(0); let first = mono() - t
  func soft(_ a: ArraySlice<Float>, _ l: ArraySlice<UInt8>) -> [Float] { let a = Array(a), l = Array(l); var o = [Float](repeating: 0, count: 4352), mx = -Float.infinity, s: Float = 0; for i in 0..<4352 where l[i] == 1 { mx = max(mx, a[i]) }; for i in 0..<4352 where l[i] == 1 { o[i] = exp(a[i] - mx); s += o[i] }; for i in 0..<4352 { o[i] /= s }; return o }
  var same = 0, worst: Float = 0, shift: Float = 0, one: Float = 0, times: [Double] = []; let a = Use.now(); var outs: [[Float]] = []
  for i in 0..<n { t = mono(); outs.append(await m.once(i)); times.append(mono() - t) }; let b = Use.now()
  for i in 0..<n { let r = i * 4352..<(i + 1) * 4352, x = soft(outs[i][0..<4352], legal[r]), y = soft(ref[r], legal[r]); let tv = zip(x, y).reduce(Float(0)) { $0 + abs($1.0 - $1.1) } / 2; shift += tv; worst = max(worst, tv); one = max(one, zip(x, y).map { abs($0 - $1) }.max()!); if x.firstIndex(of: x.max()!) == y.firstIndex(of: y.max()!) { same += 1 } }
  Out.p(String(format: "R|maia|%@ on %@|first %.1f ms, then %@|same first choice %d of %d, largest error in one move's chance %.2f points, largest shift %.2f, average %.3f|CPU energy %.2f mJ a move|memory %.0f MB, Neural Engine %.0f MB", size, units, 1000 * first, stats(times), same, n, 100 * one, 100 * worst, 100 * shift / Float(n), 1000 * (b.joule - a.joule) / Double(n), b.mb, b.neural))
  var lone: [Double] = []; for i in 0..<8 { try? await Task.sleep(for: .seconds(2)); t = mono(); _ = await m.once(i); lone.append(mono() - t) }; Out.p("R|maia alone|\(size) on \(units), one move every 2 s|\(stats(lone))")
}

struct Row50: FetchableRecord, Decodable { var id, begun, white, black, opening: String; var result, how, label, moves, you: Int; var accuracyWhite, accuracyBlack: Double; var graph: Data }
struct GameRecord: Decodable { struct Review: Decodable { let scores: [[Score?]?], lines: [String?], found: [[Int]] }; enum Score: Decodable { case cp(Int), mate(String); init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let i = try? c.decode(Int.self) { self = .cp(i) } else { self = .mate(try c.decode(String.self)) } } }; let id, log: String, left: [Int?], review: Review? }
let listSQL = "select id, begun, result, how, white, black, label, moves, opening, you, accuracyWhite, accuracyBlack, graph from library where deleted is null and finished = 1 order by begun desc limit 50"
func dbURL(_ n: Int) -> URL { let u = ownFolder.appending(path: "games\(n).sqlite"); if !FileManager.default.fileExists(atPath: u.path) { let t = mono(); try! FileManager.default.copyItem(atPath: path("games\(n).sqlite"), toPath: u.path); Out.p("R|db|copied games\(n) in \(ms(mono() - t))") }; return u }
func openDB(_ u: URL) throws -> DatabasePool { var c = Configuration(); c.label = "bench"; return try DatabasePool(path: u.path, configuration: c) }
func testDB(_ n: Int) throws {
  let u = dbURL(n); var t = mono(); var a = Use.now(); let d = try openDB(u); let opened = mono() - t; t = mono(); let rows = try d.read { try Row50.fetchAll($0, sql: listSQL) }; Out.p("R|db \(n)|open|\(ms(opened))|first 50 games|\(ms(mono() - t)), \(rows.count) rows")
  func many(_ name: String, _ k: Int, _ f: (Int) throws -> Void) rethrows { var x: [Double] = []; for i in 0..<k { let t = mono(); try f(i); x.append(mono() - t) }; Out.p("R|db \(n)|\(name)|\(stats(x))") }
  try many("first 50 games, again", 60) { _ in _ = try d.read { try Row50.fetchAll($0, sql: listSQL) } }
  try many("search for ital*", 60) { _ in _ = try d.read { try String.fetchAll($0, sql: "select id from search where words match 'ital*' limit 200") } }
  try many("search for player77* sicil*", 60) { _ in _ = try d.read { try String.fetchAll($0, sql: "select id from search where words match 'player77* sicil*' limit 200") } }
  let ids = try d.read { try String.fetchAll($0, sql: "select id from library order by random() limit 400") }; let dec = JSONDecoder()
  try many("read one game's record", 100) { i in _ = try d.read { try Data.fetchOne($0, sql: "select body from record where name = ?", arguments: ["game-" + ids[i]]) } }
  try many("read and decode one game with its review", 100) { i in let b = try d.read { try Data.fetchOne($0, sql: "select body from record where name = ?", arguments: ["game-" + ids[100 + i]])! }; _ = try dec.decode(GameRecord.self, from: b) }
  let body = try d.read { try Data.fetchOne($0, sql: "select body from record where name = ?", arguments: ["game-" + ids[0]])! }; a = Use.now()
  try many("save a move", 600) { _ in try d.write { try $0.execute(sql: "update record set body = ?, unsent = 1, edit = edit + 1 where name = ?", arguments: [body, "game-" + ids[0]]); try $0.execute(sql: "update library set moves = moves + 1 where id = ?", arguments: [ids[0]]) } }
  Out.p("R|db \(n)|600 moves saved|\(Use.now().since(a))")
  try many("replay every puzzle attempt", 3) { _ in try d.read { db in var r = 1000.0, rd = 350.0; let q = log(10.0) / 400; let c = try Row.fetchCursor(db, sql: "select rating, deviation, solved, at from entry where kind = 1 order by at, device"); while let x = try c.next() { let rj: Double = x[0], dj: Double = x[1], s: Double = x[2]; let g = 1 / sqrt(1 + 3 * q * q * dj * dj / (.pi * .pi)), e = 1 / (1 + pow(10, -g * (r - rj) / 400)), dd = 1 / (q * q * g * g * e * (1 - e)); r += q / (1 / (rd * rd) + 1 / dd) * g * (s - e); rd = max(30, sqrt(1 / (1 / (rd * rd) + 1 / dd))) } } }
  t = mono(); a = Use.now(); var k = 0; try d.read { db in let c = try Data.fetchCursor(db, sql: "select body from record where kind = 1"); while let b = try c.next() { k += try dec.decode(GameRecord.self, from: b).log.utf8.count } }; Out.p("R|db \(n)|read every game again to rebuild the lists|\(Use.now().since(a))")
  let back = ownFolder.appending(path: "copy.sqlite"); try? FileManager.default.removeItem(at: back)
  t = mono(); try d.writeWithoutTransaction { _ = try $0.checkpoint(.truncate) }; let ck = mono() - t; t = mono(); try d.barrierWriteWithoutTransaction { _ in try FileManager.default.copyItem(at: u, to: back) }; Out.p("R|db \(n)|safety copy by copying the file|\(ms(mono() - t)) after \(ms(ck)) of tidying"); try? FileManager.default.removeItem(at: back)
  t = mono(); try d.writeWithoutTransaction { try $0.execute(sql: "vacuum into ?", arguments: [back.path]) }; Out.p("R|db \(n)|safety copy by vacuum|\(ms(mono() - t))"); try? FileManager.default.removeItem(at: back)
  // sync: 200 records arriving in one batch, merged and saved
  let batch = try d.read { try Row.fetchAll($0, sql: "select name, body from record where kind = 1 limit 200").map { ($0["name"] as String, $0["body"] as Data) } }; t = mono(); a = Use.now()
  let done = try batch.map { ($0.0, $0.1, try dec.decode(GameRecord.self, from: $0.1)) }; try d.write { db in for (n, b, g) in done { let old = try Data.fetchOne(db, sql: "select body from record where name = ?", arguments: [n]); if old != b { Out.p("differs") }; try db.execute(sql: "update record set body = ?, unsent = 0 where name = ?", arguments: [b, n]); try db.execute(sql: "update library set moves = ? where id = ?", arguments: [g.left.count, g.id]) } }; Out.p("R|db \(n)|200 games arriving from iCloud, decoded and saved|\(Use.now().since(a))")
}
