import SwiftUI
import Testing
@testable import BoardUI

/// Words need a contrast of 4.5 to 1 against what is behind them, and pieces and marks 3 to 1.
@Suite struct DesignContrastTests {
    static func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func linear(_ shift: Int) -> Double {
                let value = Double(hex >> shift & 0xFF) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
        }
        let (high, low) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (high + 0.05) / (low + 0.05)
    }

    static let schemes: [ColorScheme] = [.light, .dark]
    static let contrasts: [ColorSchemeContrast] = [.standard, .increased]
    /// Words and what may be behind them.
    static let pairs: [(ink: Tone, ground: Tone)] = [
        (.ink, .paper), (.soft, .paper), (.ink, .wash), (.soft, .wash), (.hot, .paper), (.onHot, .hot), (.paper, .ink),
    ]

    @Test(arguments: schemes, contrasts) func wordsReadOnTheirGrounds(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        for (ink, ground) in Self.pairs {
            let found = Self.ratio(ink.hex(scheme, contrast), ground.hex(scheme, contrast))
            #expect(found >= 4.5, "\(ink.name) on \(ground.name): \(found)")
        }
    }

    @Test(arguments: schemes) func increaseContrastNeverWeakensWords(scheme: ColorScheme) {
        for (ink, ground) in Self.pairs {
            #expect(Self.ratio(ink.hex(scheme, .increased), ground.hex(scheme, .increased)) >= Self.ratio(ink.hex(scheme, .standard), ground.hex(scheme, .standard)),
                    "\(ink.name) on \(ground.name)")
        }
    }

    /// A piece is seen by its body or by its edge.
    @Test(arguments: schemes, contrasts) func bothSidesStandOutOnBothSquares(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        for square in [Tone.squareLight, .squareDark] {
            let ground = square.hex(scheme, contrast)
            for side in PieceColours.Side.allCases {
                let piece = PieceColours(side, scheme: scheme, contrast: contrast)
                let found = max(Self.ratio(piece.body, ground), Self.ratio(piece.edge, ground))
                #expect(found >= 3, "\(side) on \(square.name): \(found)")
            }
        }
        let white = PieceColours(.white, scheme: scheme, contrast: contrast), black = PieceColours(.black, scheme: scheme, contrast: contrast)
        #expect(Self.ratio(white.body, black.body) >= 7)
    }

    @Test(arguments: schemes) func increaseContrastSetsTheSquaresFurtherApart(scheme: ColorScheme) {
        func apart(_ contrast: ColorSchemeContrast) -> Double {
            Self.ratio(Tone.squareLight.hex(scheme, contrast), Tone.squareDark.hex(scheme, contrast))
        }
        #expect(apart(.increased) > apart(.standard))
    }

    /// Where a piece may go is a dark square with a pale edge: one of the two stands out on either square.
    @Test(arguments: schemes, contrasts) func targetsStandOutOnBothSquares(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        for square in [Tone.squareLight, .squareDark] {
            let ground = square.hex(scheme, contrast)
            let found = max(Self.ratio(BoardPalette.blackHex, ground), Self.ratio(BoardPalette.chalkHex, ground))
            #expect(found >= 3, "on \(square.name): \(found)")
        }
    }

    /// Vermilion as a symbol or a large word on a field.
    @Test(arguments: schemes, contrasts) func theHotColourShowsOnAField(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        #expect(Self.ratio(Tone.hot.hex(scheme, contrast), Tone.wash.hex(scheme, contrast)) >= 3)
    }

    /// The last move, the chosen square and check tint a square: the coordinate on it must still read.
    @Test(arguments: schemes, contrasts) func coordinatesReadOnEverySquare(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        let palette = BoardPalette(scheme: scheme, contrast: contrast)
        for onDark in [true, false] {
            let plain = Self.ratio(palette.inkHex(onDark: onDark), palette.squareHex(onDark: onDark))
            #expect(plain >= 4.5, "plain \(onDark ? "dark" : "light"): \(plain)")
            for mark in BoardPalette.Mark.allCases {
                let found = Self.ratio(palette.inkHex(onDark: onDark, mark: mark), palette.tintedHex(mark, onDark: onDark))
                #expect(found >= 4.5, "\(mark) on \(onDark ? "dark" : "light"): \(found)")
            }
        }
    }
}

@Suite struct MotionTests {
    @Test func aSlideTakesLongerTheFartherItGoesWithinItsBounds() {
        #expect(Motion.slide(squares: 1) == 0.14)
        #expect(Motion.slide(squares: 7) == 0.22)
        #expect(Motion.slide(squares: 12) == 0.22)
        #expect(Motion.slide(squares: 4) > 0.14 && Motion.slide(squares: 4) < 0.22)
    }
}
