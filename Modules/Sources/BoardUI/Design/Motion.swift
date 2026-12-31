import Foundation

/// How long things take, in seconds. Nothing moves while you think.
public enum Motion {
    /// A piece goes straight and stops dead; a long way takes a little longer.
    public static func slide(squares: Double) -> Double {
        let far = min(max(squares - 1, 0) / 6, 1)
        return ((0.14 + 0.08 * far) * 1000).rounded() / 1000
    }

    /// A dragged piece settling on its square.
    public static let drop = 0.08
    public static let lift = 0.1
    /// A mark landing, large to its size.
    public static let stamp = 0.16
    /// The colour that floods your band when your turn arrives: there at once, held, then let go.
    public static let floodHold = 0.7
    public static let floodOut = 0.3
    /// The bar crossing to the side that moves.
    public static let turnBar = 0.2
    public static let topple = 0.5
    public static let arrow = 0.22
    /// The colour on the square of a brilliant or strong move, fading.
    public static let celebrate = 0.9
    /// One ring round it, from the square outwards.
    public static let ring = 0.6
    /// The board jumping as a `!!` lands.
    public static let jolt = 0.24
    /// Between the two taps of a double stamp, as in its sound.
    public static let stampGap = 0.11
    /// From one screen to another.
    public static let screen = 0.25
    public static let fade = 0.15
}
