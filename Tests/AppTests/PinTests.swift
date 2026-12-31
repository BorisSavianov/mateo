import BoardUI
import Review
import SwiftUI
import Testing
@testable import MateoTest

/// The stamps that name a kind of move: the chess marks, told apart without colour.
@MainActor @Suite struct PinTests {
    @Test func noTwoKindsShareShapeAndSign() {
        let looks = MoveLabel.allCases.map { "\(Pin.Look($0).shape) \(Pin.Look($0).sign)" }
        #expect(Set(looks).count == MoveLabel.allCases.count)
    }

    @Test func theSignsAreTheChessMarks() {
        let marks: [(MoveLabel, String)] = [(.brilliant, "!!"), (.strong, "!"), (.inaccuracy, "?!"), (.mistake, "?"), (.blunder, "??")]
        for (label, mark) in marks { #expect(Pin.Look(label).sign == .mark(mark)) }
    }

    /// A `!!` comes down from higher than a `!`, and both from higher than the rest.
    @Test func theBetterTheMoveTheFurtherItsPinComesDown() {
        #expect(MoveLabel.brilliant.landsFrom > MoveLabel.strong.landsFrom)
        for label in MoveLabel.allCases where label != .brilliant && label != .strong {
            #expect(label.landsFrom < MoveLabel.strong.landsFrom)
        }
    }

    @Test func slipsAreDiamondsAndGoodMovesAreSquares() {
        for label in [MoveLabel.inaccuracy, .mistake, .blunder] { #expect(Pin.Look(label).shape == .diamond) }
        for label in [MoveLabel.brilliant, .strong, .best, .opening] { #expect(Pin.Look(label).shape == .square) }
    }

    @Test(arguments: MoveLabel.allCases) func theSignStandsOutFromItsFace(label: MoveLabel) {
        let look = Pin.Look(label)
        for scheme in [ColorScheme.light, .dark] {
            for contrast in [ColorSchemeContrast.standard, .increased] {
                let lights = [look.ink, look.face].map { luminance($0.hex(scheme, contrast)) }
                #expect((lights.max()! + 0.05) / (lights.min()! + 0.05) >= 4.5, "\(label)")
            }
        }
    }

    private func luminance(_ hex: UInt32) -> Double {
        func linear(_ shift: Int) -> Double {
            let value = Double(hex >> shift & 0xFF) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }
}
