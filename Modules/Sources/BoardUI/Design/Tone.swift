import SwiftUI

/// The design's colour roles (docs/design/redesign/design.md). Screens name a role, never a value;
/// each role follows Light, Dark and Increase Contrast by itself.
public struct Tone: ShapeStyle, Sendable {
    public let name: String
    private let light, dark, lightHigh, darkHigh: UInt32

    private init(_ name: String, _ light: UInt32, _ dark: UInt32, high lightHigh: UInt32, _ darkHigh: UInt32) {
        (self.name, self.light, self.dark, self.lightHigh, self.darkHigh) = (name, light, dark, lightHigh, darkHigh)
    }

    public func hex(_ scheme: ColorScheme, _ contrast: ColorSchemeContrast) -> UInt32 {
        switch (scheme == .dark, contrast == .increased) {
        case (false, false): light
        case (true, false): dark
        case (false, true): lightHigh
        case (true, true): darkHigh
        }
    }

    /// For places that need a colour and not a style, such as a canvas or a tint.
    public func color(_ scheme: ColorScheme, _ contrast: ColorSchemeContrast = .standard) -> Color {
        Color(hex: hex(scheme, contrast))
    }

    public func resolve(in environment: EnvironmentValues) -> Color {
        color(environment.colorScheme, environment.colorSchemeContrast)
    }

    /// The page.
    public static let paper = Tone("paper", 0xECEBE7, 0x101012, high: 0xFFFFFF, 0x000000)
    /// Words, rules and symbols.
    public static let ink = Tone("ink", 0x101012, 0xF2F1EC, high: 0x000000, 0xFFFFFF)
    /// Secondary words.
    public static let soft = Tone("soft", 0x55555A, 0xA8A8AB, high: 0x2E2E32, 0xD6D6D8)
    /// Fields and pressed things.
    public static let wash = Tone("wash", 0xDEDDD7, 0x232326, high: 0xE4E4E0, 0x1C1C1E)
    /// Act now, or it has just happened.
    public static let hot = Tone("hot", 0xC52E13, 0xFF5836, high: 0x9E230E, 0xFF8266)
    /// Words on `hot`.
    public static let onHot = Tone("onHot", 0xFFFFFF, 0x101012, high: 0xFFFFFF, 0x000000)
    public static let squareLight = Tone("squareLight", 0xFAF9F4, 0x9DA397, high: 0xFFFFFF, 0xD5D9CF)
    public static let squareDark = Tone("squareDark", 0xA6AE9F, 0x62685E, high: 0x969E8E, 0x585E55)
}

extension ShapeStyle where Self == Tone {
    public static var paper: Tone { Tone.paper }
    public static var ink: Tone { Tone.ink }
    public static var soft: Tone { Tone.soft }
    public static var wash: Tone { Tone.wash }
    public static var hot: Tone { Tone.hot }
    public static var onHot: Tone { Tone.onHot }
}
