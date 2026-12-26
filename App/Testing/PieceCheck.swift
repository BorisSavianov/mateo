#if MATEO_TEST
import ChessCore

/// Can you tell every piece apart at a glance? Every kind, in both colours, on light and dark squares.
/// A piece you miss comes back three times among others, and has to be named each time.
struct PieceCheck {
    struct Question {
        let piece: Piece
        let square: Square
        let position: Position
    }

    struct Outcome: Equatable {
        let namedFirst: Int
        let returned: Int
        let namedOnReturn: Int
        var passed: Bool { namedOnReturn == returned }
    }

    static let firstRound = 24
    private static let repeats = 3

    private struct Ask {
        let piece: Piece
        let dark: Bool
        /// One of the three returns of a missed piece.
        var isReturn = false
    }

    private var random: SplitMix64
    private var asks: [Ask]
    private var index = 0
    private var missed: [Ask] = []
    private var namedFirst = 0, returned = 0, namedOnReturn = 0
    private(set) var current: Question?
    /// The pieces missed in the first round, for the report at the end.
    var missedPieces: [(piece: Piece, onDark: Bool)] { missed.map { ($0.piece, $0.dark) } }
    var number: Int { index + 1 }
    var count: Int { asks.count }

    var outcome: Outcome? {
        current == nil ? Outcome(namedFirst: namedFirst, returned: returned, namedOnReturn: namedOnReturn) : nil
    }

    init(seed: UInt64) {
        var random = SplitMix64(seed: seed)
        asks = Side.allCases.flatMap { side in
            PieceKind.allCases.flatMap { kind in
                [false, true].map { Ask(piece: Piece(side: side, kind: kind), dark: $0) }
            }
        }.shuffled(using: &random)
        self.random = random
        current = question(asks[0])
    }

    mutating func answer(_ kind: PieceKind) {
        guard current != nil else { return }
        let ask = asks[index], right = kind == ask.piece.kind
        if ask.isReturn {
            returned += 1
            if right { namedOnReturn += 1 }
        } else if index < Self.firstRound {
            if right { namedFirst += 1 } else { missed.append(ask) }
        }
        index += 1
        if index == Self.firstRound { addReturns() }
        current = index < asks.count ? question(asks[index]) : nil
    }

    /// Each missed piece three times, always with another piece before the next return.
    private mutating func addReturns() {
        guard !missed.isEmpty else { return }
        let returns = missed.flatMap { ask in
            Array(repeating: Ask(piece: ask.piece, dark: ask.dark, isReturn: true), count: Self.repeats)
        }.shuffled(using: &random)
        let others = asks.filter { other in !missed.contains { $0.piece == other.piece } }.shuffled(using: &random)
        for (offset, ask) in returns.enumerated() {
            asks.append(ask)
            if !others.isEmpty { asks.append(others[offset % others.count]) }
        }
    }

    /// A position with the piece asked about among about a dozen others.
    private mutating func question(_ ask: Ask) -> Question {
        while true {
            let square = Square.all.filter { $0.isDark == ask.dark }.randomElement(using: &random)!
            var board = [square: ask.piece]
            func place(_ piece: Piece) {
                guard let free = Square.all.filter({ board[$0] == nil && (piece.kind != .pawn || (1...6).contains($0.rank)) })
                    .randomElement(using: &random) else { return }
                board[free] = piece
            }
            guard ask.piece.kind != .pawn || (1...6).contains(square.rank) else { continue }
            for side in Side.allCases {
                if ask.piece != Piece(side: side, kind: .king) { place(Piece(side: side, kind: .king)) }
                let army: [PieceKind] = [.queen, .rook, .rook, .bishop, .bishop, .knight, .knight] + Array(repeating: .pawn, count: 8)
                for kind in army.shuffled(using: &random).prefix(Int.random(in: 4...7, using: &random)) {
                    place(Piece(side: side, kind: kind))
                }
            }
            for side in ["w", "b"] {
                if let position = try? Position(fen: Self.fen(board, side: side)) {
                    return Question(piece: ask.piece, square: square, position: position)
                }
            }
        }
    }

    private static func fen(_ board: [Square: Piece], side: String) -> String {
        let rows = (0..<8).reversed().map { rank in
            var row = "", empty = 0
            for file in 0..<8 {
                guard let piece = board[Square(file: file, rank: rank)] else { empty += 1; continue }
                if empty > 0 { row += String(empty); empty = 0 }
                row += piece.side == .white ? piece.kind.letter.uppercased() : String(piece.kind.letter)
            }
            return empty > 0 ? row + String(empty) : row
        }
        return "\(rows.joined(separator: "/")) \(side) - - 0 1"
    }
}

/// The same numbers from the same seed, so that a check can be repeated.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
