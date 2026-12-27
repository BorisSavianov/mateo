import ChessCore
import Foundation

/// What the model saw: a piece or nothing on each square, and the squares it wasn't sure of.
public struct BoardReading: Sendable, Equatable {
    public let pieces: [Square: Piece]
    public let doubtful: Set<Square>

    public init(pieces: [Square: Piece], doubtful: Set<Square>) {
        self.pieces = pieces
        self.doubtful = doubtful
    }

    /// Below this share a square is worth a second look.
    private static let sure: Float = 0.9
    /// A picture whose squares are less certain than this on average shows no board.
    private static let board: Float = 0.75

    private static let classes: [Piece?] = [nil]
        + [PieceKind.pawn, .knight, .bishop, .rook, .queen, .king].map { Piece(side: .white, kind: $0) }
        + [PieceKind.pawn, .knight, .bishop, .rook, .queen, .king].map { Piece(side: .black, kind: $0) }

    /// From the model's 13 scores for each square, a8 to h8 first and h1 last. nil if it shows no board.
    init?(scores: [Float]) {
        let count = Self.classes.count
        guard scores.count == 64 * count, scores.allSatisfy(\.isFinite) else { return nil }
        var pieces: [Square: Piece] = [:], doubtful: Set<Square> = [], total: Float = 0
        for index in 0..<64 {
            let square = Square(file: index % 8, rank: 7 - index / 8), own = scores[index * count..<(index + 1) * count]
            let best = own.max()!, share = 1 / own.reduce(0) { $0 + exp($1 - best) }
            pieces[square] = Self.classes[own.firstIndex(of: best)! - own.startIndex]
            if share < Self.sure { doubtful.insert(square) }
            total += share
        }
        guard pieces.count >= 2, total / 64 >= Self.board else { return nil }
        self.init(pieces: pieces, doubtful: doubtful)
    }

    /// The same a quarter further round, clockwise, for when it took another side for White's.
    public var turned: BoardReading {
        BoardReading(pieces: Dictionary(uniqueKeysWithValues: pieces.map { (Self.turn($0), $1) }), doubtful: Set(doubtful.map(Self.turn)))
    }

    /// Where a square goes when the board is turned a quarter clockwise.
    public static func turn(_ square: Square) -> Square { Square(file: square.rank, rank: 7 - square.file) }
}
