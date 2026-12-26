import Charts
import SwiftUI
#if os(macOS)
import AppKit
typealias NativeImage = NSImage
extension Image { init(native: NSImage) { self.init(nsImage: native) } }
#else
import UIKit
typealias NativeImage = UIImage
extension Image { init(native: UIImage) { self.init(uiImage: native) } }
#endif

@MainActor enum Art {
  static let names = ["P", "N", "B", "R", "Q", "K", "p", "n", "b", "r", "q", "k"]
  static var images: [String: Image] = [:]
  static func load(_ size: Int) { let t = mono(); for n in names { let f = (n.first!.isUppercase ? "w" : "b") + n.lowercased(); let i = NativeImage(contentsOfFile: path("\(f)-\(size).png"))!
    #if os(iOS)
    images[n] = Image(native: i.preparingForDisplay() ?? i)
    #else
    images[n] = Image(native: i)
    #endif
  }; Out.p("R|art|\(size) px|\(ms(mono() - t)) for twelve images") }
}
struct Piece: Identifiable, Equatable { let id: Int; let kind: String; var file: Int, rank: Int, gone = false }
@MainActor @Observable final class Play {
  var pieces: [Piece] = []; var from: Int?; var to: Int?; var clockA = "10:00"; var clockB = "10:00"; var white = true; var held: Int?; var at = CGPoint.zero; var graph: [Double] = [50]; var note = ""
  init() { reset() }
  func reset() { let r = ["R", "N", "B", "Q", "K", "B", "N", "R"]; var p: [Piece] = []; for f in 0..<8 { p.append(Piece(id: f, kind: r[f], file: f, rank: 0)); p.append(Piece(id: 8 + f, kind: "P", file: f, rank: 1)); p.append(Piece(id: 16 + f, kind: "p", file: f, rank: 6)); p.append(Piece(id: 24 + f, kind: r[f].lowercased(), file: f, rank: 7)) }; pieces = p; from = nil; to = nil; white = true }
  func move(_ u: String) { let c = Array(u.utf8).map(Int.init); let ff = c[0] - 97, fr = c[1] - 49, tf = c[2] - 97, tr = c[3] - 49; guard let i = pieces.firstIndex(where: { !$0.gone && $0.file == ff && $0.rank == fr }) else { return }
    if let j = pieces.firstIndex(where: { !$0.gone && $0.file == tf && $0.rank == tr }) { pieces[j].gone = true }; pieces[i].file = tf; pieces[i].rank = tr
    if pieces[i].kind.lowercased() == "k", abs(ff - tf) == 2, let k = pieces.firstIndex(where: { !$0.gone && $0.kind.lowercased() == "r" && $0.rank == fr && $0.file == (tf > ff ? 7 : 0) }) { pieces[k].file = tf > ff ? 5 : 3 }
    from = fr * 8 + ff; to = tr * 8 + tf; white.toggle() }
}
struct Squares: View, Equatable { let from: Int?, to: Int?
  var body: some View { Canvas { c, z in let s = z.width / 8
    for r in 0..<8 { for f in 0..<8 { let q = CGRect(x: CGFloat(f) * s, y: CGFloat(7 - r) * s, width: s, height: s), dark = (f + r) % 2 == 0; c.fill(Path(q), with: .linearGradient(Gradient(colors: dark ? [Color(red: 0.55, green: 0.33, blue: 0.41), Color(red: 0.50, green: 0.29, blue: 0.37)] : [Color(red: 0.81, green: 0.69, blue: 0.71), Color(red: 0.76, green: 0.64, blue: 0.67)]), startPoint: q.origin, endPoint: CGPoint(x: q.maxX, y: q.maxY)))
      if r * 8 + f == from || r * 8 + f == to { c.fill(Path(q), with: .color(Color(red: 0.93, green: 0.71, blue: 0.31).opacity(0.55))) } } }
    for i in 0..<8 { c.draw(Text(String(UnicodeScalar(97 + i)!)).font(.custom("Futura", size: 10)), at: CGPoint(x: (CGFloat(i) + 0.88) * s, y: 7.88 * s)); c.draw(Text("\(8 - i)").font(.custom("Futura", size: 10)), at: CGPoint(x: 0.1 * s, y: (CGFloat(i) + 0.14) * s)) } } } }
struct PieceView: View, Equatable { let p: Piece; let s: CGFloat; let held: Bool; let at: CGPoint; let glide: Double
  var body: some View { Art.images[p.kind]!.resizable().interpolation(.medium).frame(width: s, height: s).background(alignment: .bottom) { Ellipse().fill(RadialGradient(colors: [.black.opacity(held ? 0.45 : 0.3), .clear], center: .center, startRadius: 0, endRadius: s * 0.4)).frame(width: s * 0.8, height: s * 0.3).offset(y: held ? s * 0.35 : 0) }
    .scaleEffect(held ? 1.3 : 1).opacity(p.gone ? 0 : 1).position(held ? CGPoint(x: at.x, y: at.y - s * 0.6) : CGPoint(x: (CGFloat(p.file) + 0.5) * s, y: (7.5 - CGFloat(p.rank)) * s)).zIndex(held ? 9 : 0).animation(held ? nil : .easeOut(duration: glide), value: p).animation(.easeOut(duration: 0.12), value: held) } }
struct BoardView: View { @Bindable var play: Play; let side: CGFloat; var touched: ((DragGesture.Value) -> Void)?
  var body: some View { let s = side / 8
    ZStack { Squares(from: play.from, to: play.to).equatable(); ForEach(play.pieces) { p in PieceView(p: p, s: s, held: play.held == p.id, at: play.held == p.id ? play.at : .zero, glide: 0.28).equatable() } }.frame(width: side, height: side).contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { v in if play.held == nil { let f = Int(v.startLocation.x / s), r = 7 - Int(v.startLocation.y / s); play.held = play.pieces.first { !$0.gone && $0.file == f && $0.rank == r }?.id }; play.at = v.location; touched?(v) }.onEnded { v in if let h = play.held, let i = play.pieces.firstIndex(where: { $0.id == h }) { let f = min(7, max(0, Int(v.location.x / s))), r = min(7, max(0, 7 - Int(v.location.y / s))); if let j = play.pieces.firstIndex(where: { !$0.gone && $0.id != h && $0.file == f && $0.rank == r }) { play.pieces[j].gone = true }; play.pieces[i].file = f; play.pieces[i].rank = r }; play.held = nil }) } }
struct Tray: View { let name: String, clock: String, lit: Bool
  var body: some View { HStack { VStack(alignment: .leading) { Text(name).font(.custom("Futura", size: 20)); Text("about 1000").font(.footnote) }; Spacer(); Text(clock).font(.custom("Futura", size: 38)).monospacedDigit() }.padding(.horizontal, 16).padding(.vertical, 8).background(LinearGradient(colors: lit ? [Color(red: 0.56, green: 0.33, blue: 0.41), Color(red: 0.29, green: 0.16, blue: 0.22)] : [Color(white: 0.09), Color(white: 0.07)], startPoint: .topLeading, endPoint: .bottomTrailing)).foregroundStyle(.white).animation(.easeInOut(duration: 0.35), value: lit) } }
struct Graph: View, Equatable { let v: [Double]
  var body: some View { Chart(Array(v.enumerated()), id: \.offset) { i, y in AreaMark(x: .value("Move", i), yStart: .value("Even", 50), yEnd: .value("White", y)).foregroundStyle(.linearGradient(colors: [.white.opacity(0.8), .purple.opacity(0.3)], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone); LineMark(x: .value("Move", i), y: .value("White", y)).foregroundStyle(.white).interpolationMethod(.monotone) }.chartXScale(domain: 0...80).chartYScale(domain: 0...100).chartXAxis(.hidden).frame(height: 120) } }
struct Screen: View { @Bindable var play: Play; let mode: String; var touched: ((DragGesture.Value) -> Void)?
  var body: some View { GeometryReader { g in let side = min(g.size.width, g.size.height * 0.62)
    VStack(spacing: 0) { Tray(name: "Opponent", clock: play.clockB, lit: !play.white); BoardView(play: play, side: side, touched: touched); Tray(name: "You", clock: play.clockA, lit: play.white); if mode == "review" { Graph(v: play.graph).equatable().padding(12) }; Text(play.note).font(.system(size: 19, weight: .semibold)).foregroundStyle(.white).padding(12).multilineTextAlignment(.center); Spacer(minLength: 0) }.frame(maxWidth: .infinity) }.background(Color(red: 0.13, green: 0.07, blue: 0.10)) } }

/// Notes every screen refresh that the main thread missed.
@MainActor final class Frames: NSObject {
  var link: CADisplayLink?, last = 0.0, gaps: [Double] = [], n = 0, period = 1 / 60.0, begun = 0.0, target = 0.0; var each: (() -> Void)?, first: (() -> Void)?
  func start() { stop()
    #if os(macOS)
    link = NSApp.windows.first?.contentView?.displayLink(target: self, selector: #selector(tick)); if link == nil { Out.p("no display link") }
    #else
    link = CADisplayLink(target: self, selector: #selector(tick))
    #endif
    link?.add(to: .main, forMode: .common); last = 0; gaps = []; n = 0 }
  @objc func tick(_ l: CADisplayLink) { period = l.duration > 0 ? l.duration : period; target = l.targetTimestamp; if last > 0 { let d = l.timestamp - last; if d > 1.5 * period { gaps.append(d - period) } } else { begun = l.timestamp }; last = l.timestamp; n += 1; first?(); first = nil; each?() }
  func stop() { link?.invalidate(); link = nil }
  func report(_ s: String, _ a: Use) { let t = last - begun; Out.p(String(format: "R|frames|%@|%.1f s, screen refreshes every %.2f ms, %d seen, %d gaps, %.2f ms of delay each second, longest %.0f ms|%@", s, t, 1000 * period, n, gaps.count, 1000 * gaps.reduce(0, +) / max(t, 0.001), 1000 * (gaps.max() ?? 0), Use.now().since(a))) }
}
