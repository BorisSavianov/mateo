public enum Side: Sendable, Hashable, CaseIterable {
    case white, black

    public var opposite: Side { self == .white ? .black : .white }
    var index: Int { self == .white ? 0 : 1 }
}

public enum PieceKind: Int, Sendable, Hashable, CaseIterable, Comparable {
    case pawn, knight, bishop, rook, queen, king

    /// The usual point value. The king has none.
    public var value: Int { [1, 3, 3, 5, 9, 0][rawValue] }

    /// The lower-case letter used in FEN and in moves such as `e7e8q`.
    public var letter: Character { ["p", "n", "b", "r", "q", "k"][rawValue] }

    init?(letter: Character) {
        guard let kind = Self.allCases.first(where: { $0.letter == letter }) else { return nil }
        self = kind
    }

    public static func < (a: PieceKind, b: PieceKind) -> Bool { a.rawValue < b.rawValue }
}

public struct Piece: Sendable, Hashable {
    public let side: Side
    public let kind: PieceKind

    public init(side: Side, kind: PieceKind) {
        self.side = side
        self.kind = kind
    }
}

public struct Square: Sendable, Hashable {
    /// 0 is a1, 7 is h1, 63 is h8.
    public let index: Int

    public init(index: Int) {
        precondition((0..<64).contains(index), "no such square")
        self.index = index
    }

    public init(file: Int, rank: Int) {
        precondition((0..<8).contains(file) && (0..<8).contains(rank), "no such square")
        index = rank * 8 + file
    }

    public init?(_ name: some StringProtocol) {
        let bytes = Array(name.utf8)
        guard bytes.count == 2,
              (UInt8(ascii: "a")...UInt8(ascii: "h")).contains(bytes[0]),
              (UInt8(ascii: "1")...UInt8(ascii: "8")).contains(bytes[1]) else { return nil }
        index = Int(bytes[1] - UInt8(ascii: "1")) * 8 + Int(bytes[0] - UInt8(ascii: "a"))
    }

    public var file: Int { index % 8 }
    public var rank: Int { index / 8 }
    public var name: String { "\(["a", "b", "c", "d", "e", "f", "g", "h"][file])\(rank + 1)" }
    public var isDark: Bool { (file + rank).isMultiple(of: 2) }

    public static let all: [Square] = (0..<64).map { Square(index: $0) }

    var bit: UInt64 { 1 << UInt64(index) }
}

public struct Move: Sendable, Hashable {
    public let from: Square
    public let to: Square
    public let promotion: PieceKind?

    public init(from: Square, to: Square, promotion: PieceKind? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    /// Reads the form chess engines use: `e2e4`, `e7e8q`, and castling as the king's move, `e1g1`.
    public init?(uci: some StringProtocol) {
        let text = Array(uci)
        guard text.count == 4 || text.count == 5,
              let from = Square(String(text[0...1])), let to = Square(String(text[2...3])) else { return nil }
        var promotion: PieceKind?
        if text.count == 5 {
            guard let kind = PieceKind(letter: text[4]), kind != .pawn, kind != .king else { return nil }
            promotion = kind
        }
        self.init(from: from, to: to, promotion: promotion)
    }

    public var uci: String { from.name + to.name + (promotion.map { String($0.letter) } ?? "") }
}
