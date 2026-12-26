// Builds the asset catalog the board draws from, out of the approved piece renders.
//
//   swiftc -O Scripts/make-assets.swift -o build/make-assets && build/make-assets docs/design/pieces
//
// Pieces are scaled to 480 pixels. For high contrast each also gets a copy with an outline, and a
// seamless tile of leather grain is made for the squares.
import CoreGraphics
import Foundation
import ImageIO

let source = URL(filePath: CommandLine.arguments[1])
let catalog = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Modules/Sources/BoardUI/Resources/Art.xcassets")
let size = 480, sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
let info = #""info" : { "author" : "xcode", "version" : 1 }"#

func context(_ side: Int, _ pixels: UnsafeMutableRawPointer) -> CGContext {
    CGContext(data: pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
              space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// The image at `size` pixels, as premultiplied RGBA.
func load(_ name: String) -> [UInt8] {
    let url = source.appending(path: "\(name).png")
    guard let data = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(data, 0, nil) else { fatalError("cannot read \(url.path)") }
    var pixels = [UInt8](repeating: 0, count: size * size * 4)
    pixels.withUnsafeMutableBytes { buffer in
        let c = context(size, buffer.baseAddress!)
        c.interpolationQuality = .high
        c.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    }
    return pixels
}

func save(_ pixels: [UInt8], side: Int, as name: String, scale: String? = nil) {
    let folder = catalog.appending(path: "\(name).imageset")
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var copy = pixels
    let image = copy.withUnsafeMutableBytes { context(side, $0.baseAddress!).makeImage()! }
    let file = CGImageDestinationCreateWithURL(folder.appending(path: "\(name).png") as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, image, nil)
    precondition(CGImageDestinationFinalize(file))
    let scaleEntry = scale.map { #", "scale" : "\#($0)""# } ?? ""
    let json = "{\n  \"images\" : [ { \"filename\" : \"\(name).png\", \"idiom\" : \"universal\"\(scaleEntry) } ],\n  \(info)\n}\n"
    try! json.write(to: folder.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
}

/// The piece drawn over its own silhouette grown by `radius` pixels in `colour`.
func outlined(_ pixels: [UInt8], colour: (UInt8, UInt8, UInt8), radius: Int) -> [UInt8] {
    let offsets = (-radius...radius).flatMap { y in (-radius...radius).map { x in (x, y) } }
        .filter { $0.0 * $0.0 + $0.1 * $0.1 <= radius * radius }
    var result = pixels
    for y in 0..<size {
        for x in 0..<size {
            var grown: UInt8 = 0
            for (dx, dy) in offsets where (0..<size).contains(x + dx) && (0..<size).contains(y + dy) {
                grown = max(grown, pixels[((y + dy) * size + x + dx) * 4 + 3])
                if grown == 255 { break }
            }
            let i = (y * size + x) * 4
            let under = Double(grown) / 255 * (1 - Double(pixels[i + 3]) / 255)
            result[i] = UInt8(min(255, Double(pixels[i]) + Double(colour.0) * under))
            result[i + 1] = UInt8(min(255, Double(pixels[i + 1]) + Double(colour.1) * under))
            result[i + 2] = UInt8(min(255, Double(pixels[i + 2]) + Double(colour.2) * under))
            result[i + 3] = UInt8(min(255, Double(pixels[i + 3]) + 255 * under))
        }
    }
    return result
}

/// Smooth noise that repeats every `period` cells, so the tile has no seam.
func noise(_ x: Double, _ y: Double, period: Int, seed: UInt64) -> Double {
    func value(_ i: Int, _ j: Int) -> Double {
        var z = UInt64((i % period + period) % period) &* 0x9E37_79B9_7F4A_7C15
            &+ UInt64((j % period + period) % period) &* 0xBF58_476D_1CE4_E5B9 &+ seed
        z = (z ^ (z >> 30)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) % 10_000) / 10_000
    }
    let i = Int(x.rounded(.down)), j = Int(y.rounded(.down))
    let fx = x - Double(i), fy = y - Double(j)
    let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
    let top = value(i, j) * (1 - sx) + value(i + 1, j) * sx
    let bottom = value(i, j + 1) * (1 - sx) + value(i + 1, j + 1) * sx
    return top * (1 - sy) + bottom * sy
}

try? FileManager.default.createDirectory(at: catalog, withIntermediateDirectories: true)
try! "{\n  \(info)\n}\n".write(to: catalog.appending(path: "Contents.json"), atomically: true, encoding: .utf8)

let kinds = ["k", "q", "r", "b", "n", "p"]
for name in kinds.flatMap({ ["w\($0)", "b\($0)"] }) + ["wk-lying", "bk-lying"] {
    let pixels = load(name)
    save(pixels, side: size, as: name)
    // Ivory pieces get a mulberry edge, plum pieces a light one.
    let colour: (UInt8, UInt8, UInt8) = name.hasPrefix("w") ? (0x3A, 0x1A, 0x28) : (0xF6, 0xEE, 0xEF)
    save(outlined(pixels, colour: colour, radius: 7), side: size, as: "\(name)-outline")
}
for name in kinds.map({ "s\($0)" }) + ["sk-lying"] { save(load(name), side: size, as: name) }

let tile = 512
var grain = [UInt8](repeating: 255, count: tile * tile * 4)
for y in 0..<tile {
    for x in 0..<tile {
        let fine = noise(Double(x) / 4, Double(y) / 4, period: tile / 4, seed: 7)
        let coarse = noise(Double(x) / 16, Double(y) / 16, period: tile / 16, seed: 11)
        let level = UInt8(max(0, min(255, 128 + (fine - 0.5) * 70 + (coarse - 0.5) * 36)))
        for channel in 0..<3 { grain[(y * tile + x) * 4 + channel] = level }
    }
}
save(grain, side: tile, as: "grain", scale: "2x")
print("Wrote \(catalog.path)")
