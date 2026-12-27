import BoardUI
import ChessCore
import Foundation
import Observation
import Scanning
import Storage

/// The analysis board: a position, the lines played from it, and setting up another one.
@MainActor
@Observable
final class AnalysisModel {
    /// The first line played, the others beside it, and where you are.
    private(set) var walk = LineWalk(start: .start, moves: [], variations: Variations(lines: [], beside: [], start: .start))
    /// The lines beside the first one, each from the start, in the order they were made.
    private(set) var lines: [[Move]] = []
    private(set) var notation: [String] = []
    let board = BoardController()
    /// The pieces being set up, or nil while playing.
    var setup: Setup?

    init() {
        board.movers = [.white, .black]
        board.onPlay = { [weak self] in self?.played($0) }
        listen()
    }

    var start: Position { walk.start }
    /// The first line, which becomes the game when it's added to Games.
    var moves: [Move] { walk.moves }
    /// The moves that lead to what the board shows.
    var path: [Move] { walk.path }
    var position: Position { walk.position }
    /// Half-moves on the board, and in the whole line that is open.
    var ply: Int { path.count }
    var count: Int { walk.line.count }

    var lastMove: String? {
        path.last.map { BoardWording.move($0, in: path.dropLast().reduce(start) { $0.applying($1) }) }
    }

    /// What has happened on the board, in words.
    var state: String {
        let position = position
        if position.legalMoves().isEmpty {
            return position.isCheck ? String(localized: "Checkmate") : String(localized: "Stalemate")
        }
        let toMove = position.sideToMove == .white ? String(localized: "White to move") : String(localized: "Black to move")
        return position.isCheck ? String(localized: "\(toMove), in check") : toMove
    }

    /// A move made on the board. At the end of the first line it goes on with it. Anywhere else it starts a line beside it,
    /// unless a line has it already.
    private func played(_ move: Move) {
        if !walk.isInBranch, walk.place == moves.count {
            replace(moves: moves + [move], lines: lines, at: moves + [move])
        } else {
            walk.play(move)
        }
        // A draw by rule doesn't stop an analysis board.
        if board.game.outcome != nil, !position.legalMoves().isEmpty { show() }
    }

    /// Goes to a place in the line that is open.
    func look(at place: Int) { go(along: Array(walk.line.prefix(max(place, 0)))) }

    func step(_ moves: Int) { look(at: ply + moves) }

    func go(along path: [Move]) {
        walk.go(along: path)
        show()
    }

    /// Goes to a move of the first line, whichever line is open.
    func lookInFirstLine(at place: Int) { go(along: Array(moves.prefix(place))) }

    /// Shows on the board where you are, unless it's there already.
    func show() {
        guard board.game.position != position || board.game.moves.isEmpty != path.isEmpty || board.game.outcome != nil else { return }
        board.follow(GameReplay.board(position, after: path.last, from: path.isEmpty ? nil : path.dropLast().reduce(start) { $0.applying($1) }))
    }

    /// Whether any line goes on from here.
    var canRemoveWhatFollows: Bool {
        !walk.isInBranch && walk.place < moves.count || !walk.variations.moves(after: path).isEmpty
    }

    /// Takes away every move after the position on the board, in all lines that pass through it.
    func removeWhatFollows() {
        let path = path
        replace(moves: walk.isInBranch ? moves : path, lines: lines.map { $0.starts(with: path) ? path : $0 }, at: path)
    }

    private func remove(_ path: [Move]) {
        replace(moves: moves, lines: lines.map { $0.starts(with: path) ? Array(path.dropLast()) : $0 }, at: walk.path)
    }

    private func listen() {
        walk.onChange = { [weak self] change in
            guard let self else { return }
            switch change {
            case .added(let line): replace(moves: moves, lines: lines + [line], at: line)
            case .removed(let path): remove(path)
            }
        }
    }

    /// Takes over other moves. What a line has in common with the first one alone is no line, and neither is the start of another.
    private func replace(moves: [Move], lines: [[Move]], at path: [Move]) {
        var kept: [[Move]] = []
        for line in lines where !moves.starts(with: line) && !kept.contains(where: { $0.starts(with: line) }) {
            // A longer line takes the place of its own beginning, so the order of the lines stays.
            if let shorter = kept.firstIndex(where: { line.starts(with: $0) }) { kept[shorter] = line } else { kept.append(line) }
        }
        self.lines = kept
        let start = start
        walk = LineWalk(start: start, moves: moves, variations: Variations(lines: kept, beside: moves, start: start))
        listen()
        var position = start
        notation = moves.map { move in
            defer { position = position.applying(move) }
            return position.san(for: move)
        }
        go(along: path)
    }

    /// Starts again from that position.
    func load(_ position: Position, moves: [Move] = [], at ply: Int? = nil) { load(position, moves: moves, lines: [], at: ply.map { Array(moves.prefix($0)) }) }

    private func load(_ position: Position, moves: [Move], lines: [[Move]], at path: [Move]?) {
        let moves = Self.legal(moves, from: position)
        walk = LineWalk(start: position, moves: [], variations: Variations(lines: [], beside: [], start: position))
        setup = nil
        replace(moves: moves, lines: lines.map { Self.legal($0, from: position) }, at: Self.legal(path ?? moves, from: position))
    }

    /// The moves up to the first that can't be played.
    private static func legal(_ moves: [Move], from start: Position) -> [Move] {
        var position = start
        return Array(moves.prefix { move in
            guard position.legalMoves().contains(move) else { return false }
            position = position.applying(move)
            return true
        })
    }

    // MARK: Keeping it

    /// The board you left open stays on this device (data reference, section 5).
    func restore(_ database: GameDatabase) async {
        guard let kept = try? await database.local("analysis"), let fen = kept["start"]?.string, let start = try? Position(fen: fen)
        else { return }
        func moves(_ json: JSON?) -> [Move] { (json?.string ?? "").split(separator: " ").compactMap { Move(uci: String($0)) } }
        let first = moves(kept["moves"])
        // Before there were several lines, only the place in the one was kept.
        load(start, moves: first, lines: (kept["lines"]?.array ?? []).map(moves),
             at: kept["path"].map(moves) ?? kept["ply"]?.int.map { Array(first.prefix(max($0, 0))) })
    }

    var kept: JSON {
        func text(_ moves: [Move]) -> JSON { .string(moves.map(\.uci).joined(separator: " ")) }
        return .object(["start": .string(start.fen), "moves": text(moves), "lines": .array(lines.map(text)), "path": text(path)])
    }

    func keep(_ database: GameDatabase) async {
        try? await database.setLocal("analysis", kept)
    }

    func record(white: String, black: String, result: GameResult?) -> GameRecord {
        .fromBoard(begun: .now, start: start, moves: moves, lines: lines, white: white, black: black, result: result)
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
