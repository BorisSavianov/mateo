// Lays captures from Scripts/capture.sh into the App Store pictures, the banners and the website's pictures.
//
//   swift Scripts/store-pictures.swift build/captures
//
// Expects <captures>/iphone69, <captures>/iphone63 and <captures>/mac. Run from the repository's root.
// The app's own colours and voice, no alpha channel (the App Store refuses one).
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    print("usage: swift Scripts/store-pictures.swift <captures>")
    exit(2)
}
let captures = URL(fileURLWithPath: arguments[1])

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

let paper = Color(hex: 0xECEBE7), ink = Color(hex: 0x101012), soft = Color(hex: 0x55555A), hot = Color(hex: 0xC52E13)

func voice(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.compressed) }

func shot(_ path: String) -> NSImage {
    let url = captures.appendingPathComponent(path)
    guard let image = NSImage(contentsOf: url), let representation = image.representations.first else {
        print("missing capture: \(url.path)")
        exit(1)
    }
    image.size = NSSize(width: representation.pixelsWide, height: representation.pixelsHigh)
    return image
}

@MainActor func write(_ view: some View, width: Int, height: Int, to path: String) {
    let renderer = ImageRenderer(content: view.frame(width: CGFloat(width), height: CGFloat(height)).background(paper).clipped()
        .environment(\.colorScheme, .light))
    renderer.scale = 1
    guard let rendered = renderer.cgImage,
          let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { exit(1) }
    context.interpolationQuality = .high
    context.draw(rendered, in: CGRect(x: 0, y: 0, width: width, height: height))
    let url = URL(fileURLWithPath: path)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let type = url.pathExtension == "jpg" ? UTType.jpeg : .png
    let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { exit(1) }
    print(path)
}

/// A capture, printed flat with a heavy ink rule.
func framed(_ image: NSImage, rule: CGFloat) -> some View {
    Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
        .padding(rule).background(ink)
}

struct Card {
    let name: String
    let capture: String
    let headline: String
    let sign: String
}

let phone = [
    Card(name: "01-play", capture: "game-light", headline: "Plays like\na person", sign: "!"),
    Card(name: "02-review", capture: "review-moment-light", headline: "Tells you\nwhy", sign: "!"),
    Card(name: "03-puzzles", capture: "puzzle-light", headline: "Practice what\nyou missed", sign: "?"),
    Card(name: "04-summary", capture: "review-summary-light", headline: "Every game,\ngone over", sign: "!?"),
    Card(name: "05-progress", capture: "progress-light", headline: "Watch it\nadd up", sign: "+"),
    Card(name: "06-dark", capture: "game-dark", headline: "Quiet while\nyou think", sign: "="),
]

let mac = [
    Card(name: "01-review", capture: "review-moment-light", headline: "Every key moment, explained", sign: "!"),
    Card(name: "02-play", capture: "game-light", headline: "Sit down to a real game", sign: "!"),
    Card(name: "03-moves", capture: "review-moves-light", headline: "The whole game, move by move", sign: "!?"),
    Card(name: "04-line", capture: "review-line-light", headline: "Try your own line", sign: "="),
    Card(name: "05-progress", capture: "progress-light", headline: "Watch it add up", sign: "+"),
]

struct PhoneCard: View {
    let card: Card
    let image: NSImage
    let unit: CGFloat // one point of the 1320-wide design

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Text(card.headline).font(voice(178 * unit)).lineSpacing(-58 * unit).foregroundStyle(ink)
                    .fixedSize()
                Spacer(minLength: 0)
                Text(card.sign).font(voice(250 * unit)).foregroundStyle(hot).fixedSize()
                    .padding(.top, -30 * unit)
            }
            .padding(.horizontal, 96 * unit)
            .frame(height: 560 * unit, alignment: .center)
            framed(image, rule: 10 * unit)
                .padding(.bottom, 80 * unit)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, 40 * unit)
    }
}

struct MacCard: View {
    let card: Card
    let image: NSImage

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(card.headline).font(voice(170)).foregroundStyle(ink).fixedSize()
                Spacer(minLength: 0)
                Text(card.sign).font(voice(220)).foregroundStyle(hot).fixedSize()
            }
            .frame(width: 2300)
            .frame(height: 340)
            framed(image, rule: 8)
                .frame(width: 2316, height: 1380, alignment: .top)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

struct Banner: View {
    let width: CGFloat
    let height: CGFloat
    let phone: NSImage

    var body: some View {
        let unit = height / 640
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Mateo").font(voice(250 * unit)).foregroundStyle(ink).fixedSize()
                    .padding(.bottom, -10 * unit)
                Rectangle().fill(hot).frame(width: 330 * unit, height: 16 * unit)
                    .padding(.bottom, 28 * unit)
                Text("Chess that says it out loud").font(voice(66 * unit)).foregroundStyle(ink).fixedSize()
                Text("Free and open source, for iPhone and Mac").font(.system(size: 30 * unit, weight: .medium)).foregroundStyle(soft).fixedSize()
                    .padding(.top, 14 * unit)
            }
            .padding(.leading, 84 * unit)
            Spacer(minLength: 0)
            ZStack(alignment: .topLeading) {
                framed(phone, rule: 7 * unit)
                    .frame(width: 330 * unit)
                    .frame(height: height, alignment: .top)
                    .offset(y: 56 * unit)
                Text("!!").font(voice(230 * unit)).foregroundStyle(hot).fixedSize()
                    .offset(x: -130 * unit, y: 40 * unit)
            }
            .padding(.trailing, 84 * unit)
        }
    }
}

/// The App Store's product page header. Narrow screens cut its sides off, so the words stay in the middle.
struct Header: View {
    let left: NSImage
    let right: NSImage

    func device(_ image: NSImage) -> some View {
        framed(image, rule: 14)
            .frame(width: 640)
            .frame(height: 1646, alignment: .top)
            .offset(y: 190)
    }

    var body: some View {
        ZStack {
            HStack {
                device(left)
                Spacer(minLength: 0)
                device(right)
            }
            .padding(.horizontal, 230)
            VStack(spacing: 0) {
                Text("!!").font(voice(560)).foregroundStyle(hot).fixedSize()
                    .padding(.bottom, -70)
                Text("Mateo").font(voice(520)).foregroundStyle(ink).fixedSize()
                    .padding(.bottom, -20)
                Text("Chess that says it out loud").font(voice(130)).foregroundStyle(ink).fixedSize()
            }
        }
    }
}

/// The App Store's search result picture: what the app is, and the app itself.
struct SearchResult: View {
    let screens: [NSImage]

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("Chess that says it out loud").font(voice(330)).foregroundStyle(ink).fixedSize()
                Spacer(minLength: 0)
                Text("!!").font(voice(430)).foregroundStyle(hot).fixedSize()
            }
            .padding(.horizontal, 190)
            .frame(height: 620)
            HStack(alignment: .top, spacing: 150) {
                ForEach(Array(screens.enumerated()), id: \.offset) { _, image in
                    framed(image, rule: 16).frame(width: 1040)
                }
            }
            .frame(height: 1940, alignment: .top)
            .clipped()
        }
    }
}

@MainActor func run() {
    for (folder, size, output) in [("iphone69", (1320, 2868), "iphone-6.9"), ("iphone63", (1206, 2622), "iphone-6.3")] {
        for card in phone {
            write(PhoneCard(card: card, image: shot("\(folder)/\(card.capture).png"), unit: CGFloat(size.0) / 1320),
                  width: size.0, height: size.1, to: "store/screenshots/\(output)/\(card.name).png")
        }
    }
    for card in mac {
        write(MacCard(card: card, image: shot("mac/\(card.capture).png")), width: 2880, height: 1800, to: "store/screenshots/mac/\(card.name).png")
    }
    let hero = shot("iphone69/game-light.png")
    write(Banner(width: 1280, height: 640, phone: hero), width: 1280, height: 640, to: "store/banners/github-social.png")
    write(Banner(width: 1200, height: 630, phone: hero), width: 1200, height: 630, to: "site/img/og.png")
    write(Banner(width: 1600, height: 640, phone: hero), width: 1600, height: 640, to: "docs/pictures/banner.png")
    write(Header(left: hero, right: shot("iphone69/review-moment-light.png")), width: 3840, height: 1646,
          to: "store/banners/appstore-header.png")
    write(SearchResult(screens: [hero, shot("iphone69/review-moment-light.png"), shot("iphone69/puzzle-light.png")]), width: 3840, height: 2560,
          to: "store/banners/appstore-search.png")
    // The website's and README's own pictures, without headlines.
    let plain = [("iphone69/game-light.png", "game", 603, 1311), ("iphone69/puzzle-light.png", "puzzle", 603, 1311),
                 ("mac/review-moment-light.png", "review", 1440, 900)]
    for (capture, name, width, height) in plain {
        let image = shot(capture)
        write(Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit), width: width, height: height,
              to: "site/img/screens/\(name).jpg")
    }
}

MainActor.assumeIsolated { run() }
