import BoardUI
import Review
import SwiftUI

extension MoveLabel {
    /// How large its pin starts. The better the move, the further it has to come down.
    var landsFrom: CGFloat {
        switch self {
        case .brilliant: 3.2
        case .strong: 2.2
        default: 1.6
        }
    }
}

/// The stamp that names a kind of move (D-021): the chess mark on a square, a diamond or a circle, so that
/// shape, sign and colour all differ.
struct Pin: View {
    let label: MoveLabel
    var size: CGFloat = 24
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.boardHighContrast) private var highContrast

    struct Look {
        enum Shape { case square, diamond, circle }
        enum Sign: Hashable { case mark(String), tick, book, missed }

        let shape: Shape
        let sign: Sign
        /// The stamp's face, what is written on it, and the frame round it.
        let face: Tone, ink: Tone, frame: Tone

        init(_ label: MoveLabel) {
            (shape, sign, face, ink, frame) = switch label {
            case .brilliant: (.square, .mark("!!"), .hot, .onHot, .hot)
            case .strong: (.square, .mark("!"), .ink, .paper, .ink)
            case .best: (.square, .tick, .paper, .ink, .ink)
            case .opening: (.square, .book, .paper, .ink, .ink)
            case .inaccuracy: (.diamond, .mark("?!"), .paper, .ink, .ink)
            case .mistake: (.diamond, .mark("?"), .ink, .paper, .ink)
            case .blunder: (.diamond, .mark("??"), .hot, .onHot, .hot)
            case .missedWin: (.circle, .missed, .paper, .ink, .hot)
            }
        }
    }

    var body: some View {
        let look = Look(label), contrast = highContrast ? .increased : contrast
        Canvas { context, canvas in
            // Drawn 44 across, with the middle at the centre.
            context.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            context.scaleBy(x: canvas.width / 44, y: canvas.height / 44)
            let outline = Self.outline(look.shape)
            // A rim of paper parts the stamp from the piece or the line under it.
            context.stroke(outline, with: .color(Tone.paper.color(scheme, contrast)), lineWidth: 5)
            context.fill(outline, with: .color(look.face.color(scheme, contrast)))
            context.stroke(outline, with: .color(look.frame.color(scheme, contrast)), lineWidth: 3)
            draw(look, ink: look.ink.color(scheme, contrast), in: context)
        }
        .frame(width: size, height: size)
        // The words beside a pin, or the button it sits in, name the kind.
        .accessibilityHidden(true)
    }

    private static func outline(_ shape: Look.Shape) -> Path {
        switch shape {
        case .square: Path(CGRect(x: -17, y: -17, width: 34, height: 34))
        case .circle: Path(ellipseIn: CGRect(x: -18, y: -18, width: 36, height: 36))
        case .diamond:
            Path { path in
                path.addLines([CGPoint(x: 0, y: -20.5), CGPoint(x: 20.5, y: 0), CGPoint(x: 0, y: 20.5), CGPoint(x: -20.5, y: 0)])
                path.closeSubpath()
            }
        }
    }

    private func draw(_ look: Look, ink: Color, in context: GraphicsContext) {
        func line(_ points: [CGPoint], _ width: CGFloat) {
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: .color(ink), lineWidth: width)
        }
        switch look.sign {
        case .mark(let mark):
            let size: CGFloat = switch (look.shape, mark.count) {
            case (.diamond, 1): 27
            case (.diamond, _): 22
            case (_, 1): 32
            default: 29
            }
            context.draw(Text(verbatim: mark).font(Voice.font(size: size)).foregroundStyle(ink), at: .zero)
        case .tick:
            line([CGPoint(x: -10, y: 0), CGPoint(x: -3, y: 7), CGPoint(x: 10, y: -7)], 6)
        case .book:
            // Two pages and the fold between them.
            line([CGPoint(x: 0, y: -6), CGPoint(x: -10, y: -9), CGPoint(x: -10, y: 7), CGPoint(x: 0, y: 10),
                  CGPoint(x: 10, y: 7), CGPoint(x: 10, y: -9), CGPoint(x: 0, y: -6), CGPoint(x: 0, y: 10)], 3)
        case .missed:
            // A mate sign, crossed out.
            for x in [-4.0, 4] { line([CGPoint(x: x + 2, y: -10), CGPoint(x: x - 2, y: 10)], 3) }
            for y in [-4.0, 4] { line([CGPoint(x: -10, y: y), CGPoint(x: 10, y: y)], 3) }
            line([CGPoint(x: -12, y: 12), CGPoint(x: 12, y: -12)], 4)
        }
    }
}
