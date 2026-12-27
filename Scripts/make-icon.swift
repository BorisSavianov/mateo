// Draws the app icon: a heavy ink `!!` with square dots on a vermilion field (D-065).
//
//   swiftc -O Scripts/make-icon.swift -o build/make-icon && build/make-icon
import CoreGraphics
import Foundation
import ImageIO

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let icons = root.appending(path: "App/Assets.xcassets/AppIcon.appiconset")
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32) -> CGColor {
    CGColor(colorSpace: sRGB, components: [CGFloat(hex >> 16 & 0xFF) / 255, CGFloat(hex >> 8 & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, 1])!
}

func canvas(_ side: Int, opaque: Bool) -> CGContext {
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB, bitmapInfo: alpha.rawValue)!
    c.interpolationQuality = .high
    return c
}

func save(_ picture: CGImage, _ name: String) {
    let file = CGImageDestinationCreateWithURL(icons.appending(path: name) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, picture, nil)
    precondition(CGImageDestinationFinalize(file))
}

/// The full square picture at 1024 pixels. Core Graphics counts from the bottom.
let picture: CGImage = {
    let c = canvas(1024, opaque: true)
    c.setFillColor(color(0xC52E13))
    c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    c.setFillColor(color(0x101012))
    // Each mark is a stroke that narrows downwards over a square dot, as in the heaviest compressed type.
    for middle in [CGFloat(383), 641] {
        c.move(to: CGPoint(x: middle - 104, y: 858))
        c.addLine(to: CGPoint(x: middle + 104, y: 858))
        c.addLine(to: CGPoint(x: middle + 68, y: 392))
        c.addLine(to: CGPoint(x: middle - 68, y: 392))
        c.fillPath()
        c.fill(CGRect(x: middle - 90, y: 166, width: 180, height: 170))
    }
    return c.makeImage()!
}()

try! FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
save(picture, "icon-ios.png")
var entries = [#"{ "filename" : "icon-ios.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }"#]
// The Mac draws its own icons with rounded corners and a margin.
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let c = canvas(pixels, opaque: false)
        let inset = CGFloat(pixels) * 100 / 1024
        let tile = CGRect(x: inset, y: inset, width: CGFloat(pixels) - 2 * inset, height: CGFloat(pixels) - 2 * inset)
        c.addPath(CGPath(roundedRect: tile, cornerWidth: tile.width * 0.225, cornerHeight: tile.width * 0.225, transform: nil))
        c.clip()
        c.draw(picture, in: tile)
        let name = "icon-mac-\(points)@\(scale)x.png"
        save(c.makeImage()!, name)
        entries.append(#"{ "filename" : "\#(name)", "idiom" : "mac", "scale" : "\#(scale)x", "size" : "\#(points)x\#(points)" }"#)
    }
}
let json = "{\n  \"images\" : [\n    \(entries.joined(separator: ",\n    "))\n  ],\n  \"info\" : { \"author\" : \"xcode\", \"version\" : 1 }\n}\n"
try! json.write(to: icons.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
print("Wrote \(icons.path)")
