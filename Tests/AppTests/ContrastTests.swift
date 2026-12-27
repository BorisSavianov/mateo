import BoardUI
import SwiftUI
import Testing
@testable import MateoTest

/// Words need a contrast of 4.5 to 1 against what is behind them, and marks 3 to 1.
@MainActor @Suite struct ContrastTests {
    typealias Resolved = Color.Resolved

    static func resolve(_ color: Color) -> Resolved { color.resolve(in: EnvironmentValues()) }

    /// `front` laid over `back` by its opacity.
    static func over(_ front: Color, _ back: Color) -> Color {
        let f = resolve(front), b = resolve(back), a = f.opacity
        return Color(.sRGB, red: Double(f.red * a + b.red * (1 - a)), green: Double(f.green * a + b.green * (1 - a)),
                     blue: Double(f.blue * a + b.blue * (1 - a)))
    }

    static func ratio(_ a: Color, _ b: Color) -> Double {
        func luminance(_ color: Color) -> Double {
            let c = resolve(color)
            return Double(0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue)
        }
        let (high, low) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (high + 0.05) / (low + 0.05)
    }

    @Test(arguments: [ColorScheme.light, .dark]) func wordsOutsideTheBoard(scheme: ColorScheme) {
        let page = Color(scheme == .dark ? Color(hex: 0x21121A) : Color(hex: 0xEFEAEC))
        var grounds = [("page", Theme.text(scheme), page), ("button", Theme.text(scheme), Theme.pill(scheme))]
        grounds += [("quiet words", Theme.secondary(scheme), page), ("main button", .white, Theme.main(scheme)),
                    ("chosen one of a few", Theme.chosenText(scheme), Theme.chosen(scheme))]
        for strong in [true, false] { #expect(Self.ratio(Theme.mark(scheme, strong: strong), page) >= 3) }
        #expect(Self.ratio(Theme.accent(scheme), page) >= 3)
        if scheme == .dark { grounds.append(("page under the light", Theme.text(scheme), Self.over(Theme.glow, page))) }
        for color in Theme.tray(lit: true, scheme) {
            grounds.append(("name, lit tray", Theme.text(scheme), color))
            grounds.append(("status, lit tray", Theme.activeStatus(scheme), color))
        }
        for color in Theme.tray(lit: false, scheme) {
            grounds.append(("name, quiet tray", Theme.text(scheme), color))
            grounds.append(("status, quiet tray", Theme.secondary(scheme), color))
        }
        for (what, ink, ground) in grounds {
            #expect(Self.ratio(ink, ground) >= 4.5, "\(what): \(Self.ratio(ink, ground))")
        }
    }
}
