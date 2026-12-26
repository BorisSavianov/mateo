import SwiftUI

extension Color {
    /// A colour written as in the design documents, such as `0xEDB650`.
    public init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The board's colours from the design, for Light, Dark and high contrast.
struct BoardPalette: Equatable {
    let dark: Color
    let light: Color
    let highContrast: Bool
    let brass = Color(hex: 0xEDB650)
    let edge = Color(hex: 0x3A1A28)
    let check = Color(hex: 0xBF3546)
    let checkLine = Color(hex: 0xFFF6E8)

    init(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        highContrast = contrast == .increased
        if highContrast {
            dark = Color(hex: 0x9C5F75)
            light = Color(hex: 0xF6EEEF)
        } else if scheme == .dark {
            dark = Color(hex: 0x724254)
            light = Color(hex: 0xAE8D96)
        } else {
            dark = Color(hex: 0x875064)
            light = Color(hex: 0xC9ABB1)
        }
    }

    /// The colour of a letter or number written on a square.
    func ink(onDark: Bool) -> Color {
        if highContrast { return onDark ? .white : edge }
        return onDark ? Color(hex: 0xF3E6DE) : edge
    }
}
