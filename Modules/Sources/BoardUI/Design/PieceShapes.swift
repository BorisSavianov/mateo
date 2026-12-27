import ChessCore
import SwiftUI

/// The pieces, drawn in a square of 100 by 100 with y downwards: heavy flat silhouettes on one plinth,
/// each with one feature no other has.
public enum PieceShapes {
    public struct Figure: Sendable {
        /// Filled, and edged all round.
        public let body: [Path]
        /// Lines cut into it.
        public let cuts: [Path]
        /// Spots, such as the knight's eye.
        public let dots: [Path]
    }

    /// Where every piece stands.
    public static let baseline: CGFloat = 91

    public static func figure(_ kind: PieceKind) -> Figure { figures[kind]! }

    private static let figures: [PieceKind: Figure] = Dictionary(uniqueKeysWithValues: PieceKind.allCases.map { ($0, draw($0)) })

    /// Written as `x y m`, `x y l`, `c1x c1y c2x c2y x y c` and `h`, as `Path` prints itself.
    private static func path(_ text: String) -> Path { Path(text)! }

    private static func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
        Path(CGRect(x: x, y: y, width: width, height: height))
    }

    private static func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
    }

    private static func plinth(_ half: CGFloat) -> Path { box(50 - half, 79, 2 * half, baseline - 79) }

    private static func line(_ from: CGPoint, _ to: CGPoint) -> Path {
        Path { $0.move(to: from); $0.addLine(to: to) }
    }

    private static func draw(_ kind: PieceKind) -> Figure {
        switch kind {
        case .pawn:
            Figure(body: [disc(50, 35, 13.5), box(35, 46, 30, 9), path("43 53 m 57 53 l 67 80 l 33 80 l h"), plinth(24)], cuts: [], dots: [])
        case .knight:
            Figure(body: [path("33 80 m 33 68 38 60 45 54 c 39 56 34 56 30 55 c 23 63 l 16 63 11 58 12 51 c 16 43 25 36 31 30 c 34 25 38 22 43 21 c 45 10 l 54 20 l 63 11 l 66 23 l 79 30 85 46 82 60 c 81 68 78 73 76 80 c h"), plinth(27)],
                   cuts: [line(CGPoint(x: 18, y: 56), CGPoint(x: 25, y: 52)), line(CGPoint(x: 67, y: 32), CGPoint(x: 62, y: 41)),
                          line(CGPoint(x: 73, y: 46), CGPoint(x: 67, y: 53))],
                   dots: [disc(41, 35, 4.4)])
        case .bishop:
            Figure(body: [disc(50, 14, 6), path("50 17 m 70 30 74 47 63 62 c 37 62 l 26 47 30 30 50 17 c h"), box(33, 60, 34, 8),
                          path("42 67 m 58 67 l 65 80 l 35 80 l h"), plinth(25)],
                   cuts: [line(CGPoint(x: 61, y: 29), CGPoint(x: 45, y: 48))], dots: [])
        case .rook:
            Figure(body: [box(23, 18, 14, 14), box(43, 18, 14, 14), box(63, 18, 14, 14), box(23, 30, 54, 14),
                          path("32 43 m 68 43 l 70 80 l 30 80 l h"), plinth(30)],
                   cuts: [line(CGPoint(x: 33, y: 44), CGPoint(x: 67, y: 44))], dots: [])
        case .queen:
            Figure(body: [path("16 31 m 32 52 l 33 22 l 44 50 l 50 18 l 56 50 l 67 22 l 68 52 l 84 31 l 71 66 l 29 66 l h"),
                          disc(16, 29, 6), disc(33, 21, 6), disc(50, 17, 6), disc(67, 21, 6), disc(84, 29, 6),
                          box(29, 64, 42, 9), path("34 72 m 66 72 l 71 80 l 29 80 l h"), plinth(29)],
                   cuts: [line(CGPoint(x: 32, y: 69), CGPoint(x: 68, y: 69))], dots: [])
        case .king:
            Figure(body: [box(44.5, 7, 11, 32), box(34, 13, 32, 10),
                          path("50 37 m 59 28 78 31 78 45 c 78 54 70 59 66 66 c 34 66 l 30 59 22 54 22 45 c 22 31 41 28 50 37 c h"),
                          box(31, 64, 38, 9), path("35 72 m 65 72 l 72 80 l 28 80 l h"), plinth(31)],
                   cuts: [line(CGPoint(x: 34, y: 69), CGPoint(x: 66, y: 69))], dots: [])
        }
    }
}

/// How a side's pieces are painted. Black gets a pale edge where the page is dark.
public struct PieceColours: Equatable, Sendable {
    public enum Side: CaseIterable, Sendable { case white, black }

    public let body, edge, detail: UInt32
    /// How far the edge shows beyond the body, in the pieces' own units.
    public let edgeWidth: CGFloat

    public init(_ side: Side, scheme: ColorScheme, contrast: ColorSchemeContrast) {
        let high = contrast == .increased
        switch side {
        case .white:
            (body, edge, detail, edgeWidth) = (0xFFFFFF, 0x101012, 0x101012, high ? 5.5 : 4)
        case .black:
            let pale = scheme == .dark || high
            (body, edge, detail, edgeWidth) = (0x17171A, pale ? 0xF2F1EC : 0x17171A, 0xF2F1EC, high ? 3.5 : 2.4)
        }
    }
}
