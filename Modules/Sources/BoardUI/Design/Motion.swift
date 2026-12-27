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
    /// The colour that floods your band when your turn arrives: in, held, out.
    public static let floodIn = 0.12
    public static let floodHold = 0.7
    public static let floodOut = 0.3
    /// The bar crossing to the side that moves.
    public static let turnBar = 0.2
    public static let topple = 0.5
    public static let arrow = 0.22
    /// What stands in for movement with Reduce Motion.
    public static let fade = 0.15
}
