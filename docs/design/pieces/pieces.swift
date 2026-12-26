// Scratch tool: sculpts the Pocket set pieces as solid shapes and ray-traces them, for design concepts only.
import Foundation
import simd
import CoreGraphics
import ImageIO
typealias V2 = SIMD2<Float>
typealias V3 = SIMD3<Float>
let args = CommandLine.arguments
let lying = args.count > 6 && args[6] == "lying"
let outDir = args[1], N = Int(args[2])!, elev = Float(args[3])! * .pi / 180, only = args.count > 4 ? args[4] : "pnbrqk"
@inline(__always) func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
@inline(__always) func clampf(_ x: Float, _ a: Float = 0, _ b: Float = 1) -> Float { min(max(x, a), b) }
@inline(__always) func sst(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = clampf((x - a) / (b - a)); return t * t * (3 - 2 * t) }
@inline(__always) func smin(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }
@inline(__always) func smax(_ a: Float, _ b: Float, _ k: Float) -> Float { -smin(-a, -b, k) }
func bez(_ a: V2, _ b: V2, _ c: V2, _ d: V2, _ n: Int = 44) -> [V2] {
    (1...n).map { i in let t = Float(i) / Float(n), u = 1 - t; return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t) }
}
@inline(__always) func m(_ x: Float, _ y: Float) -> V2 { V2(x / 100, (87 - y) / 100) }          // 100-unit cell to model space
/// A signed distance to a closed outline, stored on a grid so it can be read quickly.
final class Outline {
    let nx = 880, ny = 1040; let x0: Float = -0.55, y0: Float = -0.15, s: Float = 0.00125; var g: [Float]
    init(_ p: [V2]) {
        g = [Float](repeating: 0, count: nx * ny); let nx = self.nx, ny = self.ny, x0 = self.x0, y0 = self.y0, s = self.s
        g.withUnsafeMutableBufferPointer { b in let bp = b.baseAddress!
            DispatchQueue.concurrentPerform(iterations: ny) { j in
                for i in 0..<nx { let q = V2(x0 + Float(i) * s, y0 + Float(j) * s); var d = simd_length_squared(q - p[0]); var sg: Float = 1; var k = p.count - 1
                    for a in 0..<p.count { let e = p[k] - p[a], w = q - p[a]; let bb = w - e * clampf(simd_dot(w, e) / simd_length_squared(e)); d = min(d, simd_length_squared(bb))
                        let c1 = q.y >= p[a].y, c2 = q.y < p[k].y, c3 = e.x * w.y > e.y * w.x; if (c1 && c2 && c3) || (!c1 && !c2 && !c3) { sg = -sg }; k = a }
                    bp[j * nx + i] = sg * d.squareRoot() } } }
    }
    @inline(__always) func at(_ x: Float, _ y: Float) -> Float {
        let fx = clampf((x - x0) / s, 0, Float(nx - 2)), fy = clampf((y - y0) / s, 0, Float(ny - 2)); let i = Int(fx), j = Int(fy), u = fx - Float(i), v = fy - Float(j)
        return g.withUnsafeBufferPointer { b in mixf(mixf(b[j * nx + i], b[j * nx + i + 1], u), mixf(b[(j + 1) * nx + i], b[(j + 1) * nx + i + 1], u), v) }
    }
}
func turned(_ r: [V2]) -> Outline { Outline(r + r.reversed().map { V2(-$0.x, $0.y) }) }
@inline(__always) func disc(_ q: V2, _ y: Float, _ R: Float, _ h: Float, _ rad: Float) -> Float {
    let a = q.x - (R - rad), b = abs(q.y - y) - (h - rad); return simd_length(V2(max(a, 0), max(b, 0))) + min(max(a, b), 0) - rad }
@inline(__always) func box(_ p: V3, _ c: V3, _ h: V3, _ rad: Float) -> Float { let q = abs(p - c) - (h - rad); return simd_length(simd_max(q, .zero)) + min(q.max(), 0) - rad }
struct Piece { let k: Character; var body: Outline; var top: Outline?; var baseR: Float; var bound: Float }
func stem(_ a: V2, _ b: V2, _ c: V2, _ d: V2) -> Outline { turned([a] + bez(a, b, c, d)) }
func make(_ k: Character) -> Piece {
    switch k {
    case "p": return Piece(k: k, body: stem(m(7.6, 42), m(8.6, 58), m(12, 68), m(19, 78)), top: nil, baseR: 0.242, bound: 0.72)
    case "r": return Piece(k: k, body: stem(m(14.2, 41), m(12.9, 56), m(14, 67), m(20, 78)), top: nil, baseR: 0.255, bound: 0.72)
    case "b": var t = [m(0.01, 17)]; t += bez(m(0.01, 17), m(9, 23), m(15.4, 32), m(13.8, 40)); t += bez(m(13.8, 40), m(13, 44), m(10, 47), m(8.6, 51))
        return Piece(k: k, body: stem(m(7.4, 48), m(8.4, 61), m(12, 70), m(19, 78)), top: turned(t), baseR: 0.242, bound: 0.82)
    case "q": let t = [m(0.01, 34), m(10, 34), m(16.4, 26), m(20.4, 26), m(13.6, 48), m(0.01, 48)]
        return Piece(k: k, body: stem(m(9.8, 46), m(10.4, 60), m(13, 69), m(21, 78)), top: turned(t), baseR: 0.265, bound: 0.84)
    case "k": var t = [m(0.01, 20.5)]; t += bez(m(0.01, 20.5), m(8, 20.5), m(19.4, 22), m(19.4, 30.5)); t += bez(m(19.4, 30.5), m(19.4, 37.5), m(12, 42), m(10.6, 49))
        return Piece(k: k, body: stem(m(9.8, 46), m(10.4, 60), m(13, 69), m(21, 78)), top: turned(t), baseR: 0.265, bound: 0.90)
    default: // knight outline, in the cell's own coordinates
        func n(_ x: Float, _ y: Float) -> V2 { m(x - 50, y) }
        var o = [n(34, 79)]; o += bez(n(34, 79), n(33, 66), n(46, 61), n(48.5, 48.5)); o += bez(n(48.5, 48.5), n(43, 52.5), n(39, 53), n(36, 56.5))
        o += bez(n(36, 56.5), n(33.5, 60), n(27.5, 60.5), n(25, 56.5)); o += bez(n(25, 56.5), n(22.8, 53), n(23, 49), n(26, 45)); o += bez(n(26, 45), n(30, 38.5), n(32, 33.5), n(35.5, 28.5))
        o += bez(n(35.5, 28.5), n(38, 25), n(41, 22.5), n(44.5, 21.5)); o += bez(n(44.5, 21.5), n(45, 18), n(45.6, 15), n(46.4, 12.5)); o += bez(n(46.4, 12.5), n(50, 15), n(53, 18), n(55, 21.5))
        o += bez(n(55, 21.5), n(69.5, 27), n(77, 46), n(70.5, 79)); return Piece(k: k, body: Outline(o), top: nil, baseR: 0.242, bound: 0.84)
    }
}
/// Distance to the piece and which material is there (0 body, 1 brass foot).
@inline(__always) func field(_ P: Piece, _ w: V3) -> (Float, Int) {
    // the king laid on its side: it rests on its foot and its crown, turned a little toward the viewer
    var p = w
    if lying { let yaw: Float = 0.42, c = cos(yaw), s = sin(yaw), a = V3(w.x * c + w.z * s + 0.40, w.y - 0.262, -w.x * s + w.z * c), t: Float = 0.118; p = V3(-(a.y * cos(t) + a.x * sin(t)), a.x * cos(t) - a.y * sin(t), a.z) }
    let q = V2(simd_length(V2(p.x, p.z)), p.y)
    let foot = disc(q, 0.020, P.baseR + 0.004, 0.022, 0.006)
    var d = disc(q, 0.076, P.baseR, 0.040, 0.030)
    switch P.k {
    case "p":
        d = smin(d, P.body.at(q.x, q.y), 0.030); d = smin(d, disc(q, 0.420, 0.138, 0.028, 0.027), 0.018); d = smin(d, simd_length(p - V3(0, 0.560, 0)) - 0.132, 0.014)
    case "r":
        d = smin(d, P.body.at(q.x, q.y), 0.030); d = smin(d, disc(q, 0.458, 0.186, 0.024, 0.020), 0.020)
        var c = disc(q, 0.578, 0.214, 0.096, 0.014); c = smax(c, -disc(q, 0.70, 0.142, 0.092, 0.012), 0.010)
        let a = atan2(p.x, p.z), w = Float.pi / 3, r = (a / w).rounded() * w + (Float.pi / 6), ca = cos(r), sa = sin(r)
        let r2 = r - w, cb = cos(r2), sb = sin(r2); let l1 = V3(p.x * ca - p.z * sa, p.y, p.x * sa + p.z * ca), l2 = V3(p.x * cb - p.z * sb, p.y, p.x * sb + p.z * cb)
        let cut = min(box(l1, V3(0, 0.70, 0.20), V3(0.036, 0.094, 0.12), 0.006), box(l2, V3(0, 0.70, 0.20), V3(0.036, 0.094, 0.12), 0.006))
        c = smax(c, -cut, 0.008); d = smin(d, c, 0.018)
    case "b":
        d = smin(d, P.body.at(q.x, q.y), 0.030); d = smin(d, disc(q, 0.372, 0.140, 0.027, 0.026), 0.018)
        var t = P.top!.at(q.x, q.y); let nrm = V2(10, 7) / 12.2065, c = V2(p.x, p.y) - V2(0.060, 0.580)
        let slit = max(max(abs(simd_dot(c, nrm)) - 0.0135, abs(simd_dot(c, V2(-nrm.y, nrm.x))) - 0.105), -p.z - 0.01); t = smax(t, -slit, 0.008)
        d = smin(d, t, 0.014); d = smin(d, simd_length(p - V3(0, 0.728, 0)) - 0.045, 0.012)
    case "q":
        d = smin(d, P.body.at(q.x, q.y), 0.030); d = smin(d, disc(q, 0.384, 0.152, 0.028, 0.027), 0.018)
        let a = atan2(p.x, p.z), e = 0.612 - 0.085 * (0.5 - 0.5 * cos(8 * a)); var c = P.top!.at(q.x, q.y); c = smax(c, (p.y - e) * 0.8, 0.010)
        d = smin(d, c, 0.016); d = smin(d, simd_length(p - V3(0, 0.505, 0)) - 0.118, 0.014); d = smin(d, simd_length(p - V3(0, 0.655, 0)) - 0.046, 0.016)
        let w = Float.pi / 4, r = (a / w).rounded() * w; d = smin(d, simd_length(p - V3(sin(r) * 0.198, 0.622, cos(r) * 0.198)) - 0.035, 0.012)
    case "k":
        d = smin(d, P.body.at(q.x, q.y), 0.030); d = smin(d, disc(q, 0.384, 0.152, 0.028, 0.027), 0.018); d = smin(d, P.top!.at(q.x, q.y), 0.014)
        d = smin(d, disc(q, 0.668, 0.052, 0.014, 0.012), 0.012)
        d = smin(d, min(box(p, V3(0, 0.755, 0), V3(0.031, 0.096, 0.027), 0.009), box(p, V3(0, 0.772, 0), V3(0.088, 0.031, 0.027), 0.009)), 0.010)
    default:
        d = smin(d, disc(q, 0.120, 0.196, 0.030, 0.024), 0.020)
        let i = -P.body.at(p.x, p.y); let rr = 1 - min(i / 0.150, 1); var w: Float = i > 0 ? 0.132 * max(1 - rr * rr, 0).squareRoot() * mixf(0.60, 1, sst(-0.25, 0.03, p.x)) : 0
        if i > 0 {
            // mane, cheek, eye, nostril and mouth are cut into the thickness
            let bx = p.x - 0.055, by = p.y - 0.30; let arc = simd_length(V2(bx + 0.150, by + 0.020)) - 0.262
            if p.y > 0.13 && p.y < 0.64 && p.x > 0 { let th = atan2(by, bx + 0.150); w -= 0.016 * sst(0.012, 0, abs(arc)); if arc > 0 { w -= 0.012 * sst(0.55, 1, cos(th * 34)) } }
            w -= 0.020 * sst(0.017, 0.006, simd_length(V2((p.x + 0.088) * 0.8, p.y - 0.548))); w += 0.006 * sst(0.040, 0.018, simd_length(V2(p.x + 0.088, p.y - 0.552)))
            w -= 0.016 * sst(0.014, 0.004, simd_length(V2(p.x + 0.215, p.y - 0.352))); let mo = V2(p.x + 0.205, p.y - 0.300); w -= 0.012 * sst(0.008, 0.001, abs(mo.y - mo.x * 0.25)) * sst(0.075, 0.03, abs(mo.x))
            w -= 0.050 * sst(0.040, 0, abs(p.z)) * sst(0.665, 0.70, p.y)
        }
        let h = i > 0 ? (abs(p.z) - max(w, 0.004)) * 0.62 : simd_length(V2(-i, max(abs(p.z) - 0.004, 0))) * 0.9
        d = smin(d, h, 0.022)
    }
    return foot < d ? (foot, 1) : (d, 0)
}
let fwd = V3(0, -sin(elev), -cos(elev)), up = V3(0, cos(elev), -sin(elev)), right = V3(1, 0, 0)
let key = simd_normalize(V3(-0.60, 1.12, 0.22)), fill = simd_normalize(V3(0.45, 0.55, 1.0))
/// A soft studio: one large window up and to the left, a dim one to the right, and a dark floor.
@inline(__always) func room(_ d: V3, _ rough: Float) -> Float {
    let sky = 0.16 + 0.34 * sst(-0.2, 1, d.y); let w1 = sst(0.80 - rough, 0.93 + rough * 0.3, simd_dot(d, simd_normalize(V3(-0.62, 0.66, 0.42)))), w2 = sst(0.86 - rough, 0.97 + rough * 0.2, simd_dot(d, simd_normalize(V3(0.90, 0.30, 0.10))))
    return sky + 2.6 * w1 + 0.8 * w2 }
func render(_ P: Piece, white: Bool) -> (piece: [UInt8], shadow: [UInt8]) {
    var img = [UInt8](repeating: 0, count: N * N * 4), sh = [UInt8](repeating: 0, count: N * N * 4); let span: Float = 1.6, aa = 3
    let alb = white ? V3(0.800, 0.715, 0.590) : V3(0.017, 0.0085, 0.012), brass = V3(0.80, 0.52, 0.19)
    img.withUnsafeMutableBufferPointer { ib in sh.withUnsafeMutableBufferPointer { sb in let ip = ib.baseAddress!, sp = sb.baseAddress!
        DispatchQueue.concurrentPerform(iterations: N) { j in for i in 0..<N {
            var col = V3.zero, cov: Float = 0, sha: Float = 0
            for s in 0..<(aa * aa) {
                let u = ((Float(i) + (Float(s % aa) + 0.5) / Float(aa)) / Float(N) - 0.5) * span, v = (0.5 - (Float(j) + (Float(s / aa) + 0.5) / Float(aa)) / Float(N)) * span + baseDrop
                let ro = right * u + up * v - fwd * 2; var t: Float = 0.6, hit = false, mat = 0
                for _ in 0..<220 { let r = field(P, ro + fwd * t); if r.0 < 0.0005 { hit = true; mat = r.1; break }; t += r.0 * 0.85; if t > 3.4 { break } }
                func shade(_ p: V3, _ l: V3, _ k: Float) -> Float { var res: Float = 1, d: Float = 0.012; for _ in 0..<44 { let h = field(P, p + l * d).0; res = min(res, 0.5 + 0.5 * k * h / d); if res < 0 { break }; d += clampf(h, 0.008, 0.06); if d > 1.3 { break } }; res = max(res, 0); return res * res * (3 - 2 * res) }
                func ao(_ p: V3, _ n: V3) -> Float { var o: Float = 0, w: Float = 1; for a in 1...5 { let h = 0.012 + 0.032 * Float(a); o += (h - field(P, p + n * h).0) * w; w *= 0.72 }; return clampf(1 - 2.4 * o) }
                if hit {
                    let p = ro + fwd * t, e: Float = 0.0024
                    let n = simd_normalize(V3(field(P, p + V3(e, 0, 0)).0 - field(P, p - V3(e, 0, 0)).0, field(P, p + V3(0, e, 0)).0 - field(P, p - V3(0, e, 0)).0, field(P, p + V3(0, 0, e)).0 - field(P, p - V3(0, 0, e)).0))
                    let o = ao(p, n), sd = shade(p + n * 0.003, key, 9), ndl = simd_dot(n, key), vw = -fwd, fr = pow(1 - clampf(simd_dot(n, vw)), 5), rf = simd_reflect(fwd, n); var c: V3
                    if mat == 1 { c = brass * (0.25 + 1.25 * room(rf, 0.12)) * (0.45 + 0.55 * o) * (0.55 + 0.45 * sd) }
                    else if white {
                        let wrap = clampf((ndl + 0.16) / 1.16) * (0.24 + 0.76 * sd); let warm = V3(1.0, 0.955, 0.90)
                        c = alb * (warm * (0.98 * wrap) + V3(0.25, 0.195, 0.205) * (0.35 + 0.65 * clampf(n.y * 0.5 + 0.5)) * o + V3(0.20, 0.17, 0.165) * clampf(simd_dot(n, fill)) * o)
                        c += V3(repeating: (0.026 + 0.16 * fr) * room(rf, 0.24)) * o * (0.4 + 0.6 * sd)
                    } else {
                        c = alb * (V3(1, 0.96, 0.94) * (1.25 * clampf((ndl + 0.2) / 1.2) * (0.35 + 0.65 * sd)) + V3(0.55, 0.45, 0.52) * (0.4 + 0.6 * clampf(n.y * 0.5 + 0.5)) * o + V3(0.5, 0.45, 0.47) * clampf(simd_dot(n, fill)) * o)
                        let rim = pow(1 - clampf(simd_dot(n, vw)), 2.6) * clampf(0.35 + n.y * 0.9); c += V3(1, 0.95, 0.95) * ((0.026 + 0.20 * fr) * (room(rf, 0.07) * 1.5 - 0.20)) * (0.35 + 0.65 * o) * (0.45 + 0.55 * sd) + V3(0.62, 0.42, 0.47) * (0.20 * rim * (0.3 + 0.7 * o))
                    }
                    col += c; cov += 1
                }
                // the ground under the piece takes a soft shadow, kept in its own image
                if fwd.y != 0 { let tg = -ro.y / fwd.y, g = ro + fwd * tg; let near = simd_length(V2(g.x, g.z)); if near < 1.3 { let gp = V3(g.x, 0.001, g.z); let a = shade(gp, key, 5), b = ao(gp, V3(0, 1, 0)); sha += 1 - (0.50 + 0.50 * a) * (0.38 + 0.62 * b) } }
            }
            let k = Float(aa * aa), a = cov / k; var c = cov > 0 ? col / cov : .zero; c = c / (c * 0.18 + 0.92); func enc(_ x: Float) -> Float { let y = clampf(x); return y <= 0.0031308 ? 12.92 * y : 1.055 * pow(y, 1 / 2.4) - 0.055 }
            let o = (j * N + i) * 4; for q in 0..<3 { ip[o + q] = UInt8(clampf(enc(c[q]) * a) * 255 + 0.5) }; ip[o + 3] = UInt8(a * 255 + 0.5); sp[o + 3] = UInt8(clampf(sha / k) * 255 + 0.5)
        } } } }
    return (img, sh)
}
let baseDrop: Float = args.count > 5 ? Float(args[5])! : 0.28     // how far the foot sits below the square's centre
func save(_ px: [UInt8], _ name: String) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!; let ctx = px.withUnsafeBytes { CGContext(data: UnsafeMutableRawPointer(mutating: $0.baseAddress!), width: N, height: N, bitsPerComponent: 8, bytesPerRow: N * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()! }
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(outDir)/\(name).png") as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, ctx, nil); CGImageDestinationFinalize(d)
}
for k in only { let P = make(k); let w = render(P, white: true), b = render(P, white: false); save(w.piece, "w\(k)"); save(b.piece, "b\(k)"); save(w.shadow, "s\(k)") }
