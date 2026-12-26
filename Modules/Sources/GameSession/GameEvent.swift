import ChessCore

/// One entry in a game's log.
public enum GameEvent: Sendable, Hashable {
    case move(Move)
    /// The number of half-moves taken back, 1 or 2.
    case takeback(Int)
    case end(Outcome)

    private static let results: [(GameResult, String)] = [(.white, "1-0"), (.black, "0-1"), (.draw, "1/2-1/2")]
    private static let reasons: [(EndReason, String)] = [
        (.checkmate, "checkmate"), (.resignation, "resignation"), (.time, "time"), (.stalemate, "stalemate"),
        (.repetition, "repetition"), (.fifty, "fifty"), (.material, "material"), (.timeMaterial, "time-material"),
        (.agreement, "agreement"), (.other, "other"),
    ]

    /// The form kept in a game's record: `e2e4`, `<2` or `1-0:checkmate`.
    public init?(_ text: some StringProtocol) {
        if text == "<1" || text == "<2" {
            self = .takeback(text == "<1" ? 1 : 2)
        } else if let colon = text.firstIndex(of: ":") {
            let result = String(text[..<colon]), reason = String(text[text.index(after: colon)...])
            guard let result = Self.results.first(where: { $0.1 == result })?.0,
                  let reason = Self.reasons.first(where: { $0.1 == reason })?.0 else { return nil }
            self = .end(Outcome(result, reason))
        } else {
            guard let move = Move(uci: text) else { return nil }
            self = .move(move)
        }
    }

    public var text: String {
        switch self {
        case .move(let move): move.uci
        case .takeback(let count): "<\(count)"
        case .end(let outcome):
            "\(Self.results.first { $0.0 == outcome.result }!.1):\(Self.reasons.first { $0.0 == outcome.reason }!.1)"
        }
    }
}
