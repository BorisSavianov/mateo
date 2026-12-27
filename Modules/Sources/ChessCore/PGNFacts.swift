import CryptoKit
import Foundation

/// What a game's record takes from the tags and the final position.
extension PGNGame {
    public var white: String? { name("White") }
    public var black: String? { name("Black") }
    public var whiteRating: Int? { rating("WhiteElo") }
    public var blackRating: Int? { rating("BlackElo") }

    private func name(_ tag: String) -> String? {
        guard let value = self.tag(tag), !value.isEmpty, value != "?" else { return nil }
        return value
    }

    private func rating(_ tag: String) -> Int? {
        self.tag(tag).flatMap { Int($0) }.flatMap { (1...9999).contains($0) ? $0 : nil }
    }

    /// The time control in PGN's notation, such as `600+5`, or nil without a clock.
    public var timeControl: String? {
        guard let value = tag("TimeControl"), (1...40).contains(value.utf8.count),
              value.utf8.allSatisfy({ "0123456789+/:*".utf8.contains($0) }),
              value.utf8.contains(where: { (48...57).contains($0) }) else { return nil }
        return value
    }

    // MARK: When it was played

    /// Local date and time with its offset, as much as the tags give: `2026-11-03T18:22:05+00:00`,
    /// `2026-11`, or nil.
    public var begun: String? {
        let (date, time, isUTC) = dateAndTime
        guard let date, let day = Self.day(date) else { return nil }
        guard day.count == 10, let time, let clock = Self.time(time) else { return day }
        return day + "T" + clock + (isUTC ? "+00:00" : "")
    }

    /// The tags `begun` comes from, as written.
    private var dateAndTime: (date: String?, time: String?, isUTC: Bool) {
        if let date = tag("UTCDate"), Self.day(date) != nil { return (date, tag("UTCTime"), true) }
        return (tag("Date"), tag("StartTime") ?? tag("Time"), false)
    }

    /// `2026.11.??` as `2026-11`.
    private static func day(_ tag: String) -> String? {
        let parts = tag.prefix(12).split(omittingEmptySubsequences: false) { $0 == "." || $0 == "-" || $0 == "/" }
        func number(_ i: Int, digits: ClosedRange<Int>, in range: ClosedRange<Int>) -> Int? {
            guard i < parts.count, digits.contains(parts[i].count), parts[i].allSatisfy({ $0.isASCII && $0.isNumber }),
                  let value = Int(parts[i]), range.contains(value) else { return nil }
            return value
        }
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        guard let year = number(0, digits: 4...4, in: 1...9999) else { return nil }
        var text = String(String(year + 10_000).dropFirst())
        guard let month = number(1, digits: 1...2, in: 1...12) else { return text }
        text += "-" + two(month)
        guard let day = number(2, digits: 1...2, in: 1...31) else { return text }
        return text + "-" + two(day)
    }

    /// `9:05:00` as `09:05:00`.
    private static func time(_ tag: String) -> String? {
        let parts = tag.prefix(20).split(separator: " ").first?.split(separator: ":", omittingEmptySubsequences: false) ?? []
        guard parts.count == 2 || parts.count == 3 else { return nil }
        var text: [String] = []
        for (part, limit) in zip(parts + (parts.count == 2 ? ["00"] : []), [23, 59, 60]) {
            guard (1...2).contains(part.count), part.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let value = Int(part), value <= limit else { return nil }
            text.append(value < 10 ? "0\(value)" : "\(value)")
        }
        return text.joined(separator: ":")
    }

    // MARK: Record ID

    /// The same game gets the same ID on both devices: from our own tag, from the game's address on
    /// chess.com or lichess.org, or from the game itself.
    public var recordID: String {
        if let own = tag("RecordId")?.lowercased(), own.utf8.count == 32,
           own.utf8.allSatisfy({ "0123456789abcdef".utf8.contains($0) }) {
            return own
        }
        if let address = chessComAddress ?? lichessAddress { return Self.digest(address) }
        let (date, time, _) = dateAndTime
        let result = tag("Result") ?? outcome?.result.pgn ?? "*"
        return Self.digest([tag("FEN") ?? "", moves.map(\.move.uci).joined(separator: " "), tag("White") ?? "",
                            tag("Black") ?? "", date ?? "", time ?? "", result].joined(separator: "\n"))
    }

    private static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).prefix(16).map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }

    /// The host and path of a web address, without the scheme, `www.`, query and fragment.
    private static func address(_ text: String) -> (host: String, path: [Substring]) {
        var rest = Substring(text.prefix(200))
        for scheme in ["https://", "http://"] where rest.lowercased().hasPrefix(scheme) { rest = rest.dropFirst(scheme.count) }
        if rest.lowercased().hasPrefix("www.") { rest = rest.dropFirst(4) }
        let parts = rest.prefix { $0 != "?" && $0 != "#" }.split(separator: "/", omittingEmptySubsequences: false)
        return (parts.first?.lowercased() ?? "", Array(parts.dropFirst()))
    }

    private var chessComAddress: String? {
        guard let link = tag("Link") else { return nil }
        let (host, path) = Self.address(link)
        guard host == "chess.com", let kind = path.firstIndex(where: { $0 == "live" || $0 == "daily" }),
              let number = path[(kind + 1)...].first(where: { $0 != "game" }),
              !number.isEmpty, number.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return "chess.com/\(path[kind])/\(number)"
    }

    private var lichessAddress: String? {
        guard let site = tag("Site") else { return nil }
        var (host, path) = Self.address(site)
        guard host == "lichess.org" else { return nil }
        if path.first == "game" { path.removeFirst() }
        guard let first = path.first else { return nil }
        let id = first.utf8.prefix(8)
        let isSmall = { (byte: UInt8) in (97...122).contains(byte) }
        // Eight small letters are a page's name, such as `analysis`, not a game.
        guard id.count == 8, !id.allSatisfy(isSmall),
              id.allSatisfy({ isSmall($0) || (65...90).contains($0) || (48...57).contains($0) }) else { return nil }
        return "lichess.org/" + String(decoding: id, as: UTF8.self)
    }
}

extension GameResult {
    var pgn: String {
        switch self {
        case .white: "1-0"
        case .black: "0-1"
        case .draw: "1/2-1/2"
        }
    }
}

extension Outcome {
    /// How a game in a file ended. Mate and the automatic draws come from the final position, the rest
    /// from the `Termination` tag. The file's result always counts.
    static func recorded(result: GameResult?, termination: String?, final: Position, repetitions: Int) -> Outcome? {
        let onBoard: Outcome? = if final.legalMoves().isEmpty {
            final.isCheck ? Outcome(GameResult(winner: final.sideToMove.opposite), .checkmate) : Outcome(.draw, .stalemate)
        } else if final.isDeadByMaterial {
            Outcome(.draw, .material)
        } else if repetitions >= 3 {
            Outcome(.draw, .repetition)
        } else if final.halfmoveClock >= 100 {
            Outcome(.draw, .fifty)
        } else {
            nil
        }
        if let onBoard, result == nil || result == onBoard.result { return onBoard }
        guard let result else { return nil }
        return Outcome(result, reason(for: result, termination: termination, final: final))
    }

    /// Reads Chess.com's sentence or Lichess's word. A rule the board didn't bear out is never claimed.
    private static func reason(for result: GameResult, termination: String?, final: Position) -> EndReason {
        let isDraw = result == .draw
        guard let text = termination?.prefix(200).lowercased(), !text.isEmpty else { return isDraw ? .agreement : .other }
        func ends(_ words: String) -> Bool { text.hasSuffix(words) }
        if isDraw {
            if text == "normal" || ends("drawn by agreement") { return .agreement }
            if text == "time forfeit" || ends("timeout vs insufficient material") { return .timeMaterial }
            // Lichess writes this also when time ran out and the other side couldn't have mated.
            if text == "insufficient material", !final.canWin(final.sideToMove.opposite) { return .timeMaterial }
        } else {
            if text == "normal" || ends(" won by resignation") { return .resignation }
            if text == "time forfeit" || ends(" won on time") { return .time }
        }
        return .other
    }
}

extension Position {
    /// A position as someone might paste it: the counters may be missing, and positions that no game could
    /// come near are refused.
    public init?(pasted text: String) {
        self.init(pgnFEN: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// A position from a file's `FEN` tag, or nil if no game could have reached anything like it.
    /// The counters may be missing, and are kept small so that counting on can't overflow.
    init?(pgnFEN text: String) {
        guard text.utf8.count <= 100, text.utf8.allSatisfy({ (32..<127).contains($0) }) else { return nil }
        var fields = text.split(separator: " ").map(String.init)
        if fields.count == 4 { fields.append("0") }
        if fields.count == 5 { fields.append("1") }
        guard fields.count == 6, let halfmoves = Int(fields[4]), let fullmoves = Int(fields[5]),
              (0...100_000).contains(halfmoves), (0...100_000).contains(fullmoves) else { return nil }
        fields[5] = String(max(fullmoves, 1))
        guard let position = try? Position(fen: fields.joined(separator: " ")), position.hasPossibleMaterial else { return nil }
        self = position
    }

    /// No more than sixteen pieces a side, and no more extra pieces than missing pawns could have become.
    private var hasPossibleMaterial: Bool {
        sides.indices.allSatisfy { side in
            let count = { (kind: PieceKind) in (kinds[kind.rawValue] & sides[side]).nonzeroBitCount }
            let extra = max(count(.knight) - 2, 0) + max(count(.bishop) - 2, 0) + max(count(.rook) - 2, 0) + max(count(.queen) - 1, 0)
            return sides[side].nonzeroBitCount <= 16 && count(.pawn) + extra <= 8
        }
    }
}
