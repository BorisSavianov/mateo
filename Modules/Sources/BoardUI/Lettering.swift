import SwiftUI

/// The app's own typeface. It doesn't follow Bold Text by itself, so the heavier face is chosen by name.
public enum Lettering {
    public static func face(_ weight: LegibilityWeight?) -> String {
        weight == .bold ? "Futura-Bold" : "Futura-Medium"
    }
}
