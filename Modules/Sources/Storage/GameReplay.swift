import ChessCore
import Foundation

/// A saved game as moves and positions, to step through and to write out. It reads more than a game can be
/// restored from: files play on after a draw by rule, and their clocks needn't fit their time control.
public struct GameReplay: Sendable, Equatable {
    public let start: Position
    public let moves: [Move]
    /// The position before each move, and after the last one.
    public let positions: [Position]
    /// Milliseconds left after each move, where the game says.
    public let clocks: [Int?]
    /// Each move in the usual notation.
    public let notation: [String]
    public let outcome: Outcome?
    /// The log has a move that can't be played, so the rest of the game is missing.
    public let isCut: Bool
    private let captures: [Capture]

    private struct Capture: Sendable, Equatable {
        let side: Side
        let kind: PieceKind
        let ply: Int
    }

    /// nil for an emptied game, and if the starting position can't be read.
    public init?(_ record: GameRecord) {
        guard !record.isEmptied else { return nil }
        if let fen = record.start {
            guard let position = try? Position(fen: fen) else { return nil }
            start = position
        } else {
            start = .start
        }
        var positions = [start], moves: [Move] = [], clocks: [Int?] = [], notation: [String] = [], captures: [Capture] = [], cut = false
        var position = start
        for (text, left) in record.line {
            guard let move = Move(uci: String(text)), position.legalMoves().contains(move) else { cut = true; break }
            if let victim = position.capturedSquare(by: move).flatMap({ position.piece(on: $0) }) {
                captures.append(Capture(side: position.sideToMove, kind: victim.kind, ply: moves.count + 1))
            }
            notation.append(position.san(for: move))
            position = position.applying(move)
            moves.append(move)
            positions.append(position)
            clocks.append(left)
        }
        self.moves = moves
        self.positions = positions
        self.clocks = clocks
        self.notation = notation
        self.captures = captures
        isCut = cut
        outcome = cut ? nil : record.outcome
    }

    /// The pieces `side` has taken after that many half-moves, pawns first.
    public func captured(by side: Side, at ply: Int) -> [PieceKind] {
        captures.filter { $0.side == side && $0.ply <= ply }.map(\.kind).sorted()
    }

    /// What a board shows after that many half-moves.
    public func game(at ply: Int) -> Game {
        let ply = min(max(ply, 0), moves.count)
        var game = ply == 0 ? Self.board(start) : Self.board(positions[ply], after: moves[ply - 1], from: positions[ply - 1])
        if ply == moves.count, let outcome { game.end(outcome) }
        return game
    }

    /// A game for a board that shows one position and the move that led to it. Its history starts there, so
    /// that no draw by rule stops a board where play goes on.
    public static func board(_ position: Position, after move: Move? = nil, from before: Position? = nil) -> Game {
        if let move, let before {
            var game = Game(start: counting(before))
            if (try? game.play(move)) != nil { return game }
        }
        return Game(start: counting(position))
    }

    /// The same position with the fifty-move count back at the start, once it has run out.
    private static func counting(_ position: Position) -> Position {
        guard position.halfmoveClock >= 99 else { return position }
        var fields = position.fen.split(separator: " ")
        fields[4] = "0"
        return (try? Position(fen: fields.joined(separator: " "))) ?? position
    }
}

extension GameRecord {
    /// The moves that stand after the takebacks, each with the clock noted for it.
    var line: [(move: Substring, left: Int?)] {
        var line: [(Substring, Int?)] = []
        let left = left
        for (index, event) in events.enumerated() {
            if event.hasPrefix("<") {
                line.removeLast(min(max(Int(event.dropFirst()) ?? 0, 0), line.count))
            } else if !event.contains(":") {
                line.append((event, index < left.count ? left[index] : nil))
            }
        }
        return line
    }

    static let endResults: [GameResult] = [.white, .black, .draw]
    /// In the order of `GameDatabase.reasons`, which has their names.
    static let endReasons: [EndReason] = [.checkmate, .resignation, .time, .stalemate, .repetition, .fifty, .material, .timeMaterial,
                                          .agreement, .other]

    var outcome: Outcome? {
        guard let end, let result = GameDatabase.results.firstIndex(of: end.result),
              let reason = GameDatabase.reasons.firstIndex(of: end.reason) else { return nil }
        return Outcome(Self.endResults[result], Self.endReasons[reason])
    }

    /// The end of a log, such as `1-0:resignation`.
    static func ending(_ outcome: Outcome) -> String {
        let result = endResults.firstIndex(of: outcome.result)!, reason = endReasons.firstIndex(of: outcome.reason)!
        return "\(GameDatabase.results[result]):\(GameDatabase.reasons[reason])"
    }
}
