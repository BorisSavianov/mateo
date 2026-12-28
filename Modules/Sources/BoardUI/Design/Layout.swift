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

/// A screen with little height sets its choices closer together, so that all of them are in view.
public enum Short {
    /// The least height of a column of names, moves and buttons beside a board.
    public static let moves: CGFloat = 360
    #if os(macOS)
    public static let screen: CGFloat = 760
    /// What the column beside a small board may grow to.
    public static let column: CGFloat = 620
    #else
    public static let screen: CGFloat = 720
    /// The least height of what a key moment tells, under a board that gives way to it.
    public static let told: CGFloat = 212
    /// Under this height, the largest words leave no room for a picture above the main button.
    public static let smallest: CGFloat = 640
    #endif
}

/// How large a thing you press is.
public enum Target {
    public static let least: CGFloat = 44
    /// A main action.
    public static let bar: CGFloat = 56
}
