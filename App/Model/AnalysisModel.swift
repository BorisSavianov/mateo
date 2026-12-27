import BoardUI
import ChessCore
import Foundation
import Observation
import Scanning
import Storage

/// The analysis board: a position, the line played from it, and setting up another one.
@MainActor
@Observable
final class AnalysisModel {
    private(set) var start = Position.start
    private(set) var moves: [Move] = []
    /// Half-moves on the board.
    private(set) var ply = 0
    /// The position before each move, and after the last one.
    private(set) var positions = [Position.start]
    private(set) var notation: [String] = []
    let board = BoardController()
    /// The pieces being set up, or nil while playing.
    var setup: Setup?

    init() {
        board.movers = [.white, .black]
        board.onPlay = { [weak self] in self?.played($0) }
    }

    var position: Position { positions[ply] }
    var count: Int { moves.count }

    var lastMove: String? {
        ply > 0 ? BoardWording.move(moves[ply - 1], in: positions[ply - 1]) : nil
    }

    /// What has happened on the board, in words.
    var state: String {
        if position.legalMoves().isEmpty {
            return position.isCheck ? String(localized: "Checkmate") : String(localized: "Stalemate")
        }
        let toMove = position.sideToMove == .white ? String(localized: "White to move") : String(localized: "Black to move")
        return position.isCheck ? String(localized: "\(toMove), in check") : toMove
    }

    /// A move made on the board. One made earlier in the line replaces what followed it.
    private func played(_ move: Move) {
        let before = position
        notation.removeSubrange(ply...)
        moves.removeSubrange(ply...)
        positions.removeSubrange((ply + 1)...)
        notation.append(before.san(for: move))
        moves.append(move)
        positions.append(before.applying(move))
        ply += 1
        // A draw by rule doesn't stop an analysis board.
        if board.game.outcome != nil, !position.legalMoves().isEmpty { show() }
    }

    func look(at place: Int) {
        ply = min(max(place, 0), count)
        show()
    }

    func step(_ moves: Int) { look(at: ply + moves) }

    private func show() {
        board.follow(GameReplay.board(position, after: ply > 0 ? moves[ply - 1] : nil, from: ply > 0 ? positions[ply - 1] : nil))
    }

    /// Starts again from that position.
    func load(_ position: Position, moves: [Move] = [], at ply: Int? = nil) {
        start = position
        self.moves = []
        positions = [position]
        notation = []
        for move in moves {
            guard let last = positions.last, last.legalMoves().contains(move) else { break }
            notation.append(last.san(for: move))
            self.moves.append(move)
            positions.append(last.applying(move))
        }
        setup = nil
        look(at: ply ?? self.moves.count)
    }

    // MARK: Keeping it

    /// The board you left open stays on this device (data reference, section 5).
    func restore(_ database: GameDatabase) async {
        guard let kept = try? await database.local("analysis"), let fen = kept["start"]?.string, let start = try? Position(fen: fen)
        else { return }
        let moves = (kept["moves"]?.string ?? "").split(separator: " ").compactMap { Move(uci: String($0)) }
        load(start, moves: moves, at: kept["ply"]?.int)
    }

    var kept: JSON {
        .object(["start": .string(start.fen), "moves": .string(moves.map(\.uci).joined(separator: " ")), "ply": .int(ply)])
    }

    func keep(_ database: GameDatabase) async {
        try? await database.setLocal("analysis", kept)
    }

    func record(white: String, black: String, result: GameResult?) -> GameRecord {
        .fromBoard(begun: .now, start: start, moves: moves, white: white, black: black, result: result)
    }

    // MARK: Setting up

    func beginSetup() { setup = Setup(position) }

    /// Takes the pieces as the new position, or says why they can't be one.
    func finishSetup() {
        guard let setup else { return }
        switch setup.position {
        case .success(let position): load(position)
        case .failure(let problem): self.setup?.problem = problem.text
        }
    }
}

/// Pieces anywhere, until they make a position.
struct Setup: Equatable {
    struct Problem: Error { let text: String }

    var pieces: [Square: Piece] = [:]
    var sideToMove = Side.white
    /// The letters of FEN: K, Q, k and q.
    var castling: Set<Character> = []
    /// What a press on a square puts there, or nil to take away.
    var chosen: Piece? = Piece(side: .white, kind: .pawn)
    var problem: String?
    /// The photo it was read from, if any, and the squares worth a second look.
    private(set) var photo: ScanPicture?
    private(set) var isScanned = false
    private(set) var doubtful: Set<Square> = []

    /// A photo shows neither whose move it is nor who may castle. White is to move until you say otherwise,
    /// and castling is allowed where king and rook stand at home.
    init(scanned reading: BoardReading, photo: ScanPicture?) {
        pieces = reading.pieces
        doubtful = reading.doubtful
        castling = ["K", "Q", "k", "q"]
        self.photo = photo
        isScanned = true
    }

    /// Turns the pieces a quarter clockwise, when the photo was taken from another side.
    mutating func turn() {
        problem = nil
        pieces = Dictionary(uniqueKeysWithValues: pieces.map { (BoardReading.turn($0), $1) })
        doubtful = Set(doubtful.map(BoardReading.turn))
    }

    init(_ position: Position) {
        for square in Square.all { pieces[square] = position.piece(on: square) }
        sideToMove = position.sideToMove
        castling = Set(position.fen.split(separator: " ")[2].filter { $0 != "-" })
    }

    mutating func press(_ square: Square) {
        problem = nil
        doubtful.remove(square)
        pieces[square] = pieces[square] == chosen ? nil : chosen
    }

    mutating func clear() {
        problem = nil
        pieces = [:]
        doubtful = []
        castling = []
    }

    /// Which rights the pieces leave open.
    func canCastle(_ letter: Character) -> Bool {
        let side: Side = letter.isUppercase ? .white : .black, rank = side == .white ? 0 : 7
        return pieces[Square(file: 4, rank: rank)] == Piece(side: side, kind: .king)
            && pieces[Square(file: letter.lowercased() == "k" ? 7 : 0, rank: rank)] == Piece(side: side, kind: .rook)
    }

    var fen: String {
        let rows = (0..<8).reversed().map { rank in
            var row = "", empty = 0
            for file in 0..<8 {
                guard let piece = pieces[Square(file: file, rank: rank)] else { empty += 1; continue }
                if empty > 0 { row += "\(empty)"; empty = 0 }
                let letter = Self.letters[piece.kind]!
                row += piece.side == .white ? letter.uppercased() : letter
            }
            return empty > 0 ? row + "\(empty)" : row
        }
        let rights = String("KQkq".filter { castling.contains($0) && canCastle($0) })
        return "\(rows.joined(separator: "/")) \(sideToMove == .white ? "w" : "b") \(rights.isEmpty ? "-" : rights) - 0 1"
    }

    var position: Result<Position, Problem> {
        do {
            _ = try Position(fen: fen)
        } catch {
            let text = switch error {
            case .kings: String(localized: "Each side needs exactly one king.")
            case .pawnOnEndRank: String(localized: "A pawn can't stand on the first or last row.")
            case .kingCanBeTaken: String(localized: "The side that isn't to move is in check.")
            default: String(localized: "That can't be a position.")
            }
            return .failure(Problem(text: text))
        }
        guard let position = Position(pasted: fen) else { return .failure(Problem(text: String(localized: "There are too many pieces."))) }
        return .success(position)
    }

    private static let letters: [PieceKind: String] = [.pawn: "p", .knight: "n", .bishop: "b", .rook: "r", .queen: "q", .king: "k"]
}
