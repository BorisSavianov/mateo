// Throwaway prototype of three directions. Not part of the app.
import SwiftUI
import UniformTypeIdentifiers

enum Args {
    static func value(_ name: String) -> String? {
        let all = ProcessInfo.processInfo.arguments
        guard let index = all.firstIndex(of: "-" + name), index + 1 < all.count else { return nil }
        return all[index + 1]
    }
    static var direction: String { value("dir") ?? "flag" }
    static var screen: String { value("screen") ?? "game" }
    static var dark: Bool { value("look") == "dark" }
    static var shot: String? { value("shot") }
}

extension Color {
    init(_ hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: opacity)
    }
}

// MARK: - Position

enum Kind: String { case k, q, r, b, n, p }

struct Square: Hashable {
    var f: Int, r: Int
    init(f: Int, r: Int) { self.f = f; self.r = r }
    init(_ name: String) {
        let c = Array(name)
        f = Int(c[0].asciiValue! - 97)
        r = c[1].wholeNumberValue! - 1
    }
    var isLight: Bool { (f + r) % 2 == 1 }
    /// Its centre on a board of this width, seen from White.
    func centre(_ side: CGFloat) -> CGPoint { CGPoint(x: (CGFloat(f) + 0.5) * side / 8, y: (7.5 - CGFloat(r)) * side / 8) }
}

struct Man: Identifiable {
    let id: Int
    var kind: Kind
    let white: Bool
    var at: Square
    var fallen = false
}

@Observable final class Game {
    var men: [Man] = []
    var from: Square?
    var to: Square?

    init(_ fen: String, last: (String, String)? = nil) {
        var rank = 7, file = 0
        for c in fen {
            if c == "/" { rank -= 1; file = 0 } else if let n = c.wholeNumberValue { file += n } else {
                men.append(Man(id: men.count, kind: Kind(rawValue: c.lowercased())!, white: c.isUppercase, at: Square(f: file, r: rank)))
                file += 1
            }
        }
        if let last { from = Square(last.0); to = Square(last.1) }
    }

    func move(_ a: String, _ b: String) {
        let start = Square(a), end = Square(b)
        men.removeAll { $0.at == end }
        if let index = men.firstIndex(where: { $0.at == start }) { men[index].at = end }
        from = start
        to = end
    }

    func topple(_ square: String) {
        if let index = men.firstIndex(where: { $0.at == Square(square) }) { men[index].fallen = true }
    }

    /// The Opera Game after 9...b5: White to move.
    static var middle: Game { Game("rn2kb1r/p3qppp/2p2n2/1p2p1B1/2B1P3/1QN5/PPP2PPP/R3K2R", last: ("b7", "b5")) }
    /// After 10.Nxb5.
    static var sacrifice: Game { Game("rn2kb1r/p3qppp/2p2n2/1N2p1B1/2B1P3/1Q6/PPP2PPP/R3K2R", last: ("c3", "b5")) }
}

// MARK: - Drawings in a cell of 100 by 100

enum Draw {
    static func path(_ drawing: String) -> Path {
        var path = Path(), command: Character = "M", numbers: [CGFloat] = [], number = ""
        func end() {
            if let value = Double(number) { numbers.append(value) }
            number = ""
            let needed = switch command { case "H", "V": 1; case "Q": 4; case "C": 6; default: 2 }
            guard numbers.count == needed else { return }
            let here = path.currentPoint ?? .zero
            switch command {
            case "M": path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "L": path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "H": path.addLine(to: CGPoint(x: numbers[0], y: here.y))
            case "V": path.addLine(to: CGPoint(x: here.x, y: numbers[0]))
            case "Q": path.addQuadCurve(to: CGPoint(x: numbers[2], y: numbers[3]), control: CGPoint(x: numbers[0], y: numbers[1]))
            case "C": path.addCurve(to: CGPoint(x: numbers[4], y: numbers[5]), control1: CGPoint(x: numbers[0], y: numbers[1]), control2: CGPoint(x: numbers[2], y: numbers[3]))
            default: break
            }
            numbers = []
        }
        for c in drawing {
            if c.isLetter {
                end()
                command = c
                if c == "Z" { path.closeSubpath() }
            } else if c == " " || (c == "-" && !number.isEmpty) {
                end()
                if c == "-" { number = "-" }
            } else {
                number.append(c)
            }
        }
        end()
        return path
    }
}

/// A piece: its silhouette, what is cut out of it in the other colour, and round parts.
struct Figure {
    var body: String
    var cut = ""
    var dots: [(CGFloat, CGFloat, CGFloat)] = []

    var path: Path {
        var path = Draw.path(body)
        for (x, y, r) in dots { path.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        return path
    }
}

struct Cell: Shape {
    let source: Path
    func path(in rect: CGRect) -> Path {
        source.applying(CGAffineTransform(scaleX: rect.width / 100, y: rect.height / 100).concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}

// MARK: - Board

/// Squares, then whatever a direction lays on them, then the pieces.
struct Board<Under: View, Piece: View, Over: View>: View {
    let game: Game
    let side: CGFloat
    let light: Color
    let dark: Color
    var coordinates: Color = .black
    @ViewBuilder var under: () -> Under
    @ViewBuilder var piece: (Man) -> Piece
    @ViewBuilder var over: () -> Over

    var body: some View {
        let s = side / 8
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                for f in 0..<8 {
                    for r in 0..<8 {
                        let square = Square(f: f, r: r)
                        context.fill(Path(CGRect(x: CGFloat(f) * s, y: CGFloat(7 - r) * s, width: s + 0.3, height: s + 0.3)), with: .color(square.isLight ? light : dark))
                    }
                }
            }
            under()
            ForEach(game.men) { man in
                piece(man)
                    .frame(width: s, height: s)
                    .position(man.at.centre(side))
                    .transition(.asymmetric(insertion: .identity, removal: .scale(scale: 0.4).combined(with: .opacity)))
            }
            ForEach(0..<8, id: \.self) { i in
                Text(verbatim: "\(8 - i)").position(x: s * 0.1, y: CGFloat(i) * s + s * 0.14)
                Text(verbatim: String(UnicodeScalar(UInt8(97 + i)))).position(x: CGFloat(i + 1) * s - s * 0.08, y: side - s * 0.11)
            }
            .font(.system(size: s * 0.165, weight: .semibold))
            .foregroundStyle(coordinates.opacity(0.75))
            over()
        }
        .frame(width: side, height: side)
    }
}

/// A tint over one square.
struct Tint: View {
    let square: Square
    let side: CGFloat
    let colour: Color
    var body: some View { Rectangle().fill(colour).frame(width: side / 8, height: side / 8).position(square.centre(side)) }
}

struct Frame: View {
    let square: Square
    let side: CGFloat
    let colour: Color
    var width: CGFloat = 3
    var body: some View { Rectangle().strokeBorder(colour, lineWidth: width).frame(width: side / 8, height: side / 8).position(square.centre(side)) }
}

struct Arrow: Shape {
    let from: Square
    let to: Square
    func path(in rect: CGRect) -> Path {
        let a = from.centre(rect.width), b = to.centre(rect.width), s = rect.width / 8
        let length = hypot(b.x - a.x, b.y - a.y), ux = (b.x - a.x) / length, uy = (b.y - a.y) / length
        func at(_ along: CGFloat, _ across: CGFloat) -> CGPoint { CGPoint(x: a.x + ux * along - uy * across, y: a.y + uy * along + ux * across) }
        var path = Path()
        path.addLines([at(s * 0.3, s * 0.07), at(length - s * 0.42, s * 0.07), at(length - s * 0.42, s * 0.2), at(length - s * 0.08, 0),
                       at(length - s * 0.42, -s * 0.2), at(length - s * 0.42, -s * 0.07), at(s * 0.3, -s * 0.07)])
        path.closeSubpath()
        return path
    }
}

/// An evaluation graph, White above the middle line.
struct Graph: View {
    let line: Color
    let fill: Color
    let axis: Color
    var at = 18
    static let values: [Double] = [0.3, 0.3, 0.4, 0.3, 0.5, 0.7, 0.6, 1.1, 1.0, 1.2, 1.1, 1.3, 1.3, 1.6, 1.7, 1.5, 1.9, 2.3, 3.5, 3.6, 3.5, 3.7, 3.6, 3.8, 4.2, 4.1, 4.3, 4.6, 4.8, 5.4, 6.2, 6.0, 6.4]

    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(Self.values.count - 1), mid = size.height * 0.62
            func point(_ i: Int) -> CGPoint { CGPoint(x: CGFloat(i) * step, y: mid - CGFloat(Self.values[i]) / 7 * mid * 0.95) }
            var curve = Path()
            curve.move(to: point(0))
            for i in 1..<Self.values.count { curve.addLine(to: point(i)) }
            var area = curve
            area.addLine(to: CGPoint(x: size.width, y: mid))
            area.addLine(to: CGPoint(x: 0, y: mid))
            context.fill(area, with: .color(fill))
            context.stroke(Path { $0.move(to: CGPoint(x: 0, y: mid)); $0.addLine(to: CGPoint(x: size.width, y: mid)) }, with: .color(axis), lineWidth: 1)
            context.stroke(curve, with: .color(line), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            let here = point(at)
            context.stroke(Path { $0.move(to: CGPoint(x: here.x, y: 0)); $0.addLine(to: CGPoint(x: here.x, y: size.height)) }, with: .color(line), lineWidth: 1.5)
            context.fill(Path(ellipseIn: CGRect(x: here.x - 6, y: here.y - 6, width: 12, height: 12)), with: .color(line))
        }
    }
}

/// Where the phone screens stop for the status bar and the home bar.
struct PhoneInsets<Content: View>: View {
    @ViewBuilder var content: (CGSize) -> Content
    var body: some View { GeometryReader { proxy in content(proxy.size) } }
}

// MARK: - Entry

struct Screen: View {
    var body: some View {
        switch Args.direction {
        case "lamp": Lamplight(screen: Args.screen)
        case "bang": DoubleBang(screen: Args.screen)
        default: Flag(screen: Args.screen)
        }
    }
}

struct ProtoApp: App {
    var body: some Scene {
        #if os(macOS)
        Window("Prototype", id: "main") {
            Screen().frame(width: 1180, height: 760).preferredColorScheme(Args.dark ? .dark : .light)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        #else
        WindowGroup { Screen().preferredColorScheme(Args.dark ? .dark : .light) }
        #endif
    }
}

@main enum Entry {
    @MainActor static func main() {
        #if os(macOS)
        // With -shot the Mac screen is drawn straight to a file, by the same views as the window.
        if let file = Args.shot {
            let renderer = ImageRenderer(content: Screen().frame(width: 1180, height: 760).environment(\.colorScheme, Args.dark ? .dark : .light))
            renderer.scale = 2
            if let image = renderer.cgImage,
               let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: file) as CFURL, UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(out, image, nil)
                CGImageDestinationFinalize(out)
            }
            exit(0)
        }
        NSApplication.shared.setActivationPolicy(.regular)
        #endif
        ProtoApp.main()
    }
}
