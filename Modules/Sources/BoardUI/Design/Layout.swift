import Foundation

/// The steps space comes in.
public enum Space {
    /// Room for the close, minimise and zoom buttons at the top left of a Mac window.
    public static let windowButtons: CGFloat = 84
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
    public static let xxxl: CGFloat = 48
    /// From the edge of the screen or window to what is on it.
    #if os(macOS)
    public static let margin: CGFloat = 28
    #else
    public static let margin: CGFloat = 16
    #endif
}

/// How thick the lines are.
public enum Stroke {
    /// Between rows.
    public static let hair: CGFloat = 1.5
    /// Round a block, or above a section.
    public static let block: CGFloat = 3
    /// The bar for the side to move.
    public static let turn: CGFloat = 10
}

/// How large a thing you press is.
public enum Target {
    public static let least: CGFloat = 44
    /// A main action.
    public static let bar: CGFloat = 56
}
