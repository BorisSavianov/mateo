import BoardUI
import SwiftUI

/// The design's colours outside the board.
enum Theme {
    static func text(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0xFFF6E8 : 0x2B1720) }
    static func secondary(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0xC3ACB5 : 0x5F4954) }
    static func brassLine(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0xEDB650 : 0x9A6A17) }
    static func activeStatus(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0xFFF6E8 : 0x6D3A4B) }
    static func pill(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0x4B2F3B : 0xDDD0D6) }
    /// The main button, under white words.
    static func main(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0x8F5469 : 0x6D3A4B) }
    /// Symbols beside words.
    static func accent(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0xEDB650 : 0x6D3A4B) }
    /// The chosen one of a few, and its words.
    static func chosen(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(hex: 0x8F5469) : .white }
    static func chosenText(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white : Color(hex: 0x2B1720) }
    /// A solved puzzle.
    static func solved(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? 0x7FB374 : 0x4F7F46) }
    /// Marks on a ruler: a full move, and one side's move between them.
    static func mark(_ scheme: ColorScheme, strong: Bool) -> Color {
        scheme == .dark ? Color(hex: strong ? 0xF3E6DE : 0xA98A95) : Color(hex: strong ? 0x6D3A4B : 0x8E6B78)
    }
    /// The soft light on the dark page, at its brightest.
    static let glow = Color(hex: 0x5A2E40, opacity: 0.55)

    /// A tray's colours from left to right: lit for the side to move, quiet for the other.
    static func tray(lit: Bool, _ scheme: ColorScheme) -> [Color] {
        switch (lit, scheme) {
        case (true, .dark): [Color(hex: 0x8F5469), Color(hex: 0x4B2937)]
        case (true, _): [.white, Color(hex: 0xF3E3CC)]
        case (false, .dark): [Color(hex: 0x190D13), Color(hex: 0x190D13)]
        default: [Color(hex: 0xD3C5CC), Color(hex: 0xD3C5CC)]
        }
    }
}

/// The page behind everything, with a soft mulberry light in the dark.
struct PageBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color("Page")
            if scheme == .dark {
                RadialGradient(colors: [Theme.glow, .clear], center: .bottom, startRadius: 0, endRadius: 420)
            }
        }
        .ignoresSafeArea()
    }
}
