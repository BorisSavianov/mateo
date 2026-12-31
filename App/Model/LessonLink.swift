import ChessCore
import Review

/// The lesson that speaks to what a reading found.
enum LessonLink {
    static func id(for reading: Reading) -> String? {
        guard reading.state == .read else { return nil }
        return id(played: reading.played, moves: reading.moves, deed: reading.deeds.first, fact: reading.facts.first?.kind, in: reading.position)
    }

    /// A pawn move where pieces were right comes first, then what the best line does, then what stands out.
    static func id(played: Reading.Moves?, moves: Reading.Moves?, deed: Reading.Deed?, fact: Fact.Kind?, in position: Position) -> String {
        if played == .pawns && moves == .pieces { return "pawns-stay" }
        if let deed {
            return switch deed {
            case .bringsOut: "idle-piece"
            case .takesFile: "open-files"
            case .breaks: "pawn-breaks"
            case .gainsSpace: "space"
            case .trades: "trades"
            case .kingComes: "wake-your-king"
            case .closesIn: "attack-the-king"
            case .pushesPasser: passer(in: position)
            }
        }
        return switch fact {
        case .bareKing: "attack-the-king"
        case .passedPawn: passer(in: position)
        case .idle: "idle-piece"
        case .openFile, .halfOpenFile: "open-files"
        case .isolatedPawn, .doubledPawn, .outpost: "outposts"
        case .pawnBreak: "pawn-breaks"
        case .space: "space"
        case .homeKing: "wake-your-king"
        case .bishopPair, nil: "what-now"
        }
    }

    /// Rook endgames have a lesson of their own: no queens, at most two other pieces a side, a rook among them.
    private static func passer(in position: Position) -> String {
        let pieces = Square.all.compactMap { position.piece(on: $0) }.filter { $0.kind != .pawn && $0.kind != .king }
        let isEndgame = !pieces.contains { $0.kind == .queen } && Side.allCases.allSatisfy { side in pieces.count { $0.side == side } <= 2 }
        return isEndgame && pieces.contains { $0.kind == .rook } ? "rook-endgames" : "passed-pawns"
    }
}
