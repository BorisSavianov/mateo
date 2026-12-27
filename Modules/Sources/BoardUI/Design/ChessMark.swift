import ChessCore

/// Chess's own marks, as the app stamps them.
public enum ChessMark {
    /// What stands in the band of `side`: `+` while it is in check, `#` for a mate and the result for any
    /// other end, both on your band.
    public static func band(_ side: Side, you: Side, in game: Game) -> String? {
        guard let outcome = game.outcome else {
            return game.position.isCheck && game.position.sideToMove == side ? "+" : nil
        }
        guard side == you else { return nil }
        if outcome.reason == .checkmate { return "#" }
        return switch outcome.result {
        case .white: "1–0"
        case .black: "0–1"
        case .draw: "½–½"
        }
    }
}
