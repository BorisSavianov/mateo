public struct CastlingRights: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let whiteKingside = CastlingRights(rawValue: 1)
    public static let whiteQueenside = CastlingRights(rawValue: 2)
    public static let blackKingside = CastlingRights(rawValue: 4)
    public static let blackQueenside = CastlingRights(rawValue: 8)

    /// The FEN letter, king square and rook square of each right.
    static let all: [(right: CastlingRights, letter: Character, side: Side, king: Int, rook: Int)] = [
        (.whiteKingside, "K", .white, 4, 7), (.whiteQueenside, "Q", .white, 4, 0),
        (.blackKingside, "k", .black, 60, 63), (.blackQueenside, "q", .black, 60, 56),
    ]
}

public enum FENError: Error, Equatable {
    case fields, ranks, piece, sideToMove, castling, enPassant, counter, kings, pawnOnEndRank, kingCanBeTaken
}

public struct Position: Sendable, Hashable {
    var kinds = InlineArray<6, UInt64>(repeating: 0)
    var sides = InlineArray<2, UInt64>(repeating: 0)
    public internal(set) var sideToMove: Side = .white
    public internal(set) var castling: CastlingRights = []
    /// The square where a pawn can be taken in passing. Kept only while such a capture is legal.
    public internal(set) var enPassant: Square?
    public internal(set) var halfmoveClock = 0
    public internal(set) var fullmoveNumber = 1

    public static let start = try! Position(fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")

    public init(fen: String) throws(FENError) {
        let fields = fen.split(separator: " ")
        guard fields.count == 6 else { throw .fields }

        let ranks = fields[0].split(separator: "/", omittingEmptySubsequences: false)
        guard ranks.count == 8 else { throw .ranks }
        for (row, text) in ranks.enumerated() {
            var file = 0
            for character in text {
                if let empty = character.wholeNumberValue, (1...8).contains(empty) {
                    file += empty
                } else {
                    guard let kind = PieceKind(letter: Character(character.lowercased())) else { throw .piece }
                    guard file < 8 else { throw .ranks }
                    put(Piece(side: character.isUppercase ? .white : .black, kind: kind), on: Square(file: file, rank: 7 - row))
                    file += 1
                }
            }
            guard file == 8 else { throw .ranks }
        }

        switch fields[1] {
        case "w": sideToMove = .white
        case "b": sideToMove = .black
        default: throw .sideToMove
        }

        if fields[2] != "-" {
            for letter in fields[2] {
                guard let entry = CastlingRights.all.first(where: { $0.letter == letter }),
                      !castling.contains(entry.right) else { throw .castling }
                castling.insert(entry.right)
            }
        }
        // A right means nothing once its king or rook has left home.
        for entry in CastlingRights.all
        where piece(on: Square(index: entry.king)) != Piece(side: entry.side, kind: .king)
            || piece(on: Square(index: entry.rook)) != Piece(side: entry.side, kind: .rook) {
            castling.remove(entry.right)
        }

        // No game comes near the limit, and counting on from a huge number would overflow.
        guard let halfmoves = Int(fields[4]), (0...100_000).contains(halfmoves),
              let fullmoves = Int(fields[5]), (1...100_000).contains(fullmoves) else { throw .counter }
        halfmoveClock = halfmoves
        fullmoveNumber = fullmoves

        for side in Side.allCases where (kinds[PieceKind.king.rawValue] & sides[side.index]).nonzeroBitCount != 1 {
            throw .kings
        }
        guard kinds[PieceKind.pawn.rawValue] & 0xFF00_0000_0000_00FF == 0 else { throw .pawnOnEndRank }
        guard !isAttacked(kingIndex(sideToMove.opposite), by: sideToMove) else { throw .kingCanBeTaken }

        if fields[3] != "-" {
            let forward = sideToMove == .white ? 8 : -8
            guard let square = Square(fields[3]), square.rank == (sideToMove == .white ? 5 : 2),
                  piece(on: square) == nil, piece(on: Square(index: square.index + forward)) == nil,
                  piece(on: Square(index: square.index - forward)) == Piece(side: sideToMove.opposite, kind: .pawn)
            else { throw .enPassant }
            enPassant = square
            if !hasEnPassantCapture { enPassant = nil }
        }
    }

    public var fen: String {
        let rows = (0..<8).reversed().map { rank in
            var row = "", empty = 0
            for file in 0..<8 {
                guard let piece = piece(on: Square(file: file, rank: rank)) else { empty += 1; continue }
                if empty > 0 { row += String(empty); empty = 0 }
                row += piece.side == .white ? piece.kind.letter.uppercased() : String(piece.kind.letter)
            }
            return empty > 0 ? row + String(empty) : row
        }
        let rights = String(CastlingRights.all.filter { castling.contains($0.right) }.map(\.letter))
        return "\(rows.joined(separator: "/")) \(sideToMove == .white ? "w" : "b") \(rights.isEmpty ? "-" : rights) "
            + "\(enPassant?.name ?? "-") \(halfmoveClock) \(fullmoveNumber)"
    }

    public func piece(on square: Square) -> Piece? {
        let bit = square.bit
        guard (sides[0] | sides[1]) & bit != 0 else { return nil }
        let side: Side = sides[0] & bit != 0 ? .white : .black
        for kind in PieceKind.allCases where kinds[kind.rawValue] & bit != 0 {
            return Piece(side: side, kind: kind)
        }
        return nil
    }

    public func kingSquare(of side: Side) -> Square { Square(index: kingIndex(side)) }

    public var isCheck: Bool { isAttacked(kingIndex(sideToMove), by: sideToMove.opposite) }

    /// White's points minus Black's.
    public var materialBalance: Int {
        PieceKind.allCases.reduce(0) { total, kind in
            let board = kinds[kind.rawValue]
            return total + kind.value * ((board & sides[0]).nonzeroBitCount - (board & sides[1]).nonzeroBitCount)
        }
    }

    /// Whether `side` could still checkmate with some sequence of legal moves, judged by material alone.
    public func canWin(_ side: Side) -> Bool {
        let own = sides[side.index], other = sides[side.opposite.index]
        let pawns = kinds[0], knights = kinds[1], bishops = kinds[2], rooks = kinds[3], queens = kinds[4], kings = kinds[5]
        if own & (pawns | rooks | queens) != 0 { return true }
        if own & knights != 0 {
            return own.nonzeroBitCount > 2 || other & ~kings & ~queens != 0
        }
        if own & bishops != 0 {
            let dark: UInt64 = 0xAA55_AA55_AA55_AA55
            let oneColour = bishops & dark == 0 || bishops & ~dark == 0
            return !(oneColour && pawns == 0 && knights == 0)
        }
        return false
    }

    public var isDeadByMaterial: Bool { !canWin(.white) && !canWin(.black) }

    /// What makes two positions "the same" for the threefold rule: everything but the move counters.
    struct RepetitionKey: Hashable, Sendable {
        let pawns, knights, bishops, rooks, queens, kings, white, black: UInt64
        let side: Side
        let castling: CastlingRights
        let enPassant: Square?
    }

    var key: RepetitionKey {
        RepetitionKey(pawns: kinds[0], knights: kinds[1], bishops: kinds[2], rooks: kinds[3], queens: kinds[4], kings: kinds[5],
                      white: sides[0], black: sides[1], side: sideToMove, castling: castling, enPassant: enPassant)
    }

    public static func == (a: Position, b: Position) -> Bool {
        a.key == b.key && a.halfmoveClock == b.halfmoveClock && a.fullmoveNumber == b.fullmoveNumber
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(key)
        hasher.combine(halfmoveClock)
        hasher.combine(fullmoveNumber)
    }

    func kingIndex(_ side: Side) -> Int {
        (kinds[PieceKind.king.rawValue] & sides[side.index]).trailingZeroBitCount
    }

    /// How many of `side`'s pieces and pawns attack `square`, whether or not they could legally move there.
    public func attackCount(on square: Square, by side: Side) -> Int {
        let them = sides[side.index], occupied = sides[0] | sides[1], index = square.index
        let attackers = Attacks.pawn[side.opposite.index][index] & kinds[0] | Attacks.knight[index] & kinds[1]
            | Attacks.king[index] & kinds[5] | Attacks.bishop(index, occupied) & (kinds[2] | kinds[4])
            | Attacks.rook(index, occupied) & (kinds[3] | kinds[4])
        return (attackers & them).nonzeroBitCount
    }

    public var pieceCount: Int { (sides[0] | sides[1]).nonzeroBitCount }

    func isAttacked(_ square: Int, by side: Side) -> Bool {
        let them = sides[side.index], occupied = sides[0] | sides[1]
        return Attacks.pawn[side.opposite.index][square] & kinds[0] & them != 0
            || Attacks.knight[square] & kinds[1] & them != 0
            || Attacks.king[square] & kinds[5] & them != 0
            || Attacks.bishop(square, occupied) & (kinds[2] | kinds[4]) & them != 0
            || Attacks.rook(square, occupied) & (kinds[3] | kinds[4]) & them != 0
    }

    mutating func put(_ piece: Piece, on square: Square) {
        kinds[piece.kind.rawValue] |= square.bit
        sides[piece.side.index] |= square.bit
    }

    mutating func clear(_ square: Square) {
        for kind in 0..<6 { kinds[kind] &= ~square.bit }
        sides[0] &= ~square.bit
        sides[1] &= ~square.bit
    }
}
