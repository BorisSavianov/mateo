import SwiftUI

extension Color {
    /// A colour written as in the design documents, such as `0xECEBE7`.
    public init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The board's colours from the design, for Light, Dark and high contrast.
public struct BoardPalette: Equatable, Sendable {
    public let scheme: ColorScheme
    public let contrast: ColorSchemeContrast
    public var highContrast: Bool { contrast == .increased }

    public init(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        self.scheme = scheme
        self.contrast = contrast
    }

    public var dark: Color { Color(hex: squareHex(onDark: true)) }
    public var light: Color { Color(hex: squareHex(onDark: false)) }

    /// A role's colour as this board shows it, which is in high contrast when the board is.
    func color(_ tone: Tone) -> Color { tone.color(scheme, contrast) }

    /// The darkest and the palest of the design, for edges that must show on any square.
    static let blackHex: UInt32 = 0x101012, chalkHex: UInt32 = 0xF2F1EC
    var black: Color { Color(hex: Self.blackHex) }
    var chalk: Color { Color(hex: Self.chalkHex) }

    /// What tints a whole square.
    public enum Mark: CaseIterable, Sendable { case lastMove, selected, check }

    private func strength(_ mark: Mark) -> Double {
        switch mark {
        case .lastMove: scheme == .dark || highContrast ? 0.3 : 0.36
        case .selected, .check: 1
        }
    }

    public func fill(_ mark: Mark) -> Color { color(.hot).opacity(strength(mark)) }

    func squareHex(onDark: Bool) -> UInt32 { (onDark ? Tone.squareDark : .squareLight).hex(scheme, contrast) }

    /// A square with a mark on it, as it looks.
    func tintedHex(_ mark: Mark, onDark: Bool) -> UInt32 {
        let under = squareHex(onDark: onDark), over = Tone.hot.hex(scheme, contrast), amount = strength(mark)
        return [16, 8, 0].reduce(0) { result, shift in
            let a = Double(over >> shift & 0xFF), b = Double(under >> shift & 0xFF)
            return result | UInt32((a * amount + b * (1 - amount)).rounded()) << shift
        }
    }

    /// The colour of a letter or number written on a square.
    func inkHex(onDark: Bool) -> UInt32 {
        let pale = scheme == .dark && onDark
        if highContrast { return pale ? 0xFFFFFF : 0x000000 }
        return pale ? 0xF2F1EC : 0x101012
    }

    func inkHex(onDark: Bool, mark: Mark) -> UInt32 {
        mark == .lastMove ? inkHex(onDark: onDark) : Tone.onHot.hex(scheme, contrast)
    }

    public func ink(onDark: Bool) -> Color { Color(hex: inkHex(onDark: onDark)) }

    public func ink(onDark: Bool, mark: Mark) -> Color { Color(hex: inkHex(onDark: onDark, mark: mark)) }
}
