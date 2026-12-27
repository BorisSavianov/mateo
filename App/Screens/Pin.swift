import Review
import SwiftUI

/// The pin that names a kind of move (D-021), as drawn in docs/design/pins: a brass rim round a coloured face,
/// with a shape of its own for each kind, so that colour is never the only sign.
struct Pin: View {
    let label: MoveLabel
    var size: CGFloat = 24

    var body: some View {
        Canvas { context, canvas in
            // The drawings are 44 across, with the middle at the centre.
            context.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            context.scaleBy(x: canvas.width / 44, y: canvas.height / 44)
            draw(in: &context)
        }
        .frame(width: size, height: size)
        // The words beside a pin, or the button it sits in, name the kind.
        .accessibilityHidden(true)
    }

    private enum Shape { case round, star, diamond, octagon }

    private var shape: Shape {
        switch label {
        case .brilliant: .star
        case .inaccuracy, .mistake: .diamond
        case .blunder: .octagon
        case .strong, .best, .opening, .missedWin: .round
        }
    }

    private var face: (Color, Color) {
        func pair(_ top: Int, _ bottom: Int) -> (Color, Color) { (Color(rgb: top), Color(rgb: bottom)) }
        return switch label {
        case .brilliant, .strong: pair(0x0E6E7A, 0x0A505A)
        case .best: pair(0x4F7F46, 0x3A6034)
        case .opening: pair(0xF1E6D2, 0xD9C8AB)
        case .inaccuracy: pair(0xE6B63E, 0xC8931F)
        case .mistake: pair(0xCC5A22, 0xA64316)
        case .blunder: pair(0xB0202F, 0x861522)
        case .missedWin: pair(0x5E3243, 0x432230)
        }
    }

    /// Dark on the light faces, so that the mark reads.
    private var ink: Color { label == .opening || label == .inaccuracy ? Color(rgb: 0x3A1A28) : Color(rgb: 0xFBF3E4) }

    private func draw(in context: inout GraphicsContext) {
        let rim = outline(inner: false), middle = outline(inner: true)
        var shadow = context
        shadow.translateBy(x: 2.2, y: 3.4)
        shadow.opacity = 0.28
        fill(rim, with: .color(Color(rgb: 0x14060D)), in: shadow)
        fill(rim, with: .linearGradient(Gradient(stops: [.init(color: Color(rgb: 0xFBE3A6), location: 0),
                                                         .init(color: Color(rgb: 0xD39A3C), location: 0.45),
                                                         .init(color: Color(rgb: 0x8A561A), location: 1)]),
                                        startPoint: CGPoint(x: -17, y: -17), endPoint: CGPoint(x: 17, y: 17)), in: context)
        fill(middle, with: .linearGradient(Gradient(colors: [face.0, face.1]),
                                           startPoint: CGPoint(x: -14, y: -14), endPoint: CGPoint(x: 5, y: 14)), in: context)
        mark(in: context)
    }

    /// The shape, and how far its rounded corners stand out beyond its points.
    private func outline(inner: Bool) -> (path: Path, corner: CGFloat) {
        let scale: CGFloat = inner ? 0.825 : 1
        func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
            Path { path in
                path.addLines(points.map { CGPoint(x: $0.0 * scale, y: $0.1 * scale) })
                path.closeSubpath()
            }
        }
        switch shape {
        case .round:
            let radius: CGFloat = inner ? 13.2 : 16
            return (Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)), 0)
        case .star:
            // Twenty-four points, alternately out and in.
            let points = (0..<24).map { index -> (CGFloat, CGFloat) in
                let angle = CGFloat(index) * .pi / 12 - .pi / 2, radius: CGFloat = index.isMultiple(of: 2) ? 17.6 : 14.87
                return (cos(angle) * radius, sin(angle) * radius)
            }
            return (polygon(points), 1.6 * scale)
        case .diamond:
            return (polygon([(0, -18.08), (18.08, 0), (0, 18.08), (-18.08, 0)]), 5.76 * scale)
        case .octagon:
            return (polygon([(15.67, 6.49), (6.49, 15.67), (-6.49, 15.67), (-15.67, 6.49),
                             (-15.67, -6.49), (-6.49, -15.67), (6.49, -15.67), (15.67, -6.49)]), 2.56 * scale)
        }
    }

    private func fill(_ outline: (path: Path, corner: CGFloat), with shading: GraphicsContext.Shading, in context: GraphicsContext) {
        context.fill(outline.path, with: shading)
        if outline.corner > 0 { context.stroke(outline.path, with: shading, style: StrokeStyle(lineWidth: outline.corner, lineJoin: .round)) }
    }

    private func mark(in context: GraphicsContext) {
        var context = context
        let scale: CGFloat = switch shape {
        case .diamond: label == .mistake ? 0.9 : 0.8
        case .octagon: 0.8
        default: 0.98
        }
        context.scaleBy(x: scale, y: scale)
        func line(_ drawing: String, _ width: CGFloat) {
            context.stroke(Self.path(drawing), with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func dot(_ x: CGFloat, _ y: CGFloat) {
            context.fill(Path(ellipseIn: CGRect(x: x - 2.1, y: y - 2.1, width: 4.2, height: 4.2)), with: .color(ink))
        }
        switch label {
        case .brilliant:
            line("M-3.4 -7.4V1.6M3.4 -7.4V1.6", 3.7)
            dot(-3.4, 6.6)
            dot(3.4, 6.6)
        case .strong:
            line("M0 -7.4V1.6", 3.7)
            dot(0, 6.6)
        case .best:
            line("M-6.4 .4L-1.9 4.9L6.6 -4.8", 3.6)
        case .opening:
            line("M0 -4.6C-2.4 -6.4 -5.6 -6.6 -8 -5.8V5C-5.6 4.2 -2.4 4.4 0 6.2C2.4 4.4 5.6 4.2 8 5V-5.8C5.6 -6.6 2.4 -6.4 0 -4.6ZM0 -4.6V6.2", 1.9)
        case .inaccuracy:
            line("M-7.6 -4.1C-7.6 -9 -.2 -9 -.2 -4.2C-.2 -.9 -4 -1 -4 2", 3.3)
            line("M5.6 -7.4V1.6", 3.7)
            dot(-4, 6.8)
            dot(5.6, 6.6)
        case .mistake:
            line("M-3.6 -4.1C-3.6 -9 3.8 -9 3.8 -4.2C3.8 -.9 0 -1 0 2", 3.3)
            dot(0, 6.8)
        case .blunder:
            line("M-9.5 -4.1C-9.5 -9 -2.1 -9 -2.1 -4.2C-2.1 -.9 -5.9 -1 -5.9 2", 3.3)
            line("M2.3 -4.1C2.3 -9 9.7 -9 9.7 -4.2C9.7 -.9 5.9 -1 5.9 2", 3.3)
            dot(-5.9, 6.8)
            dot(5.9, 6.8)
        case .missedWin:
            context.stroke(Path(ellipseIn: CGRect(x: -5.4, y: -5.4, width: 10.8, height: 10.8)), with: .color(ink), lineWidth: 2.6)
        }
    }

    /// The part of SVG's path notation that the drawings use: M, L, H, V, C and Z, all absolute.
    static func path(_ drawing: String) -> Path {
        var path = Path(), command: Character = "M", numbers: [CGFloat] = [], number = ""
        func end() {
            if let value = Double(number) { numbers.append(value) }
            number = ""
            let needed = switch command {
            case "H", "V": 1
            case "C": 6
            default: 2
            }
            guard numbers.count == needed else { return }
            let here = path.currentPoint ?? .zero
            switch command {
            case "M": path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "L": path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "H": path.addLine(to: CGPoint(x: numbers[0], y: here.y))
            case "V": path.addLine(to: CGPoint(x: here.x, y: numbers[0]))
            case "C": path.addCurve(to: CGPoint(x: numbers[4], y: numbers[5]), control1: CGPoint(x: numbers[0], y: numbers[1]),
                                    control2: CGPoint(x: numbers[2], y: numbers[3]))
            default: break
            }
            numbers = []
        }
        for character in drawing {
            if character.isLetter {
                end()
                command = character
                if character == "Z" { path.closeSubpath() }
            } else if character == " " || (character == "-" && !number.isEmpty) {
                end()
                if character == "-" { number = "-" }
            } else {
                number.append(character)
            }
        }
        end()
        return path
    }
}

private extension Color {
    init(rgb: Int) {
        self.init(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}
