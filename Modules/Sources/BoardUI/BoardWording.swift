import ChessCore
import Foundation

/// What VoiceOver says about squares and moves.
public enum BoardWording {
    public static func name(_ kind: PieceKind) -> String {
        switch kind {
        case .pawn: String(localized: "pawn", bundle: #bundle)
        case .knight: String(localized: "knight", bundle: #bundle)
        case .bishop: String(localized: "bishop", bundle: #bundle)
        case .rook: String(localized: "rook", bundle: #bundle)
        case .queen: String(localized: "queen", bundle: #bundle)
        case .king: String(localized: "king", bundle: #bundle)
        }
    }

    public static func name(_ piece: Piece) -> String {
        piece.side == .white
            ? String(localized: "white \(name(piece.kind))", bundle: #bundle)
            : String(localized: "black \(name(piece.kind))", bundle: #bundle)
    }

    public static func square(_ square: Square, _ piece: Piece?) -> String {
        guard let piece else { return String(localized: "\(square.name), empty", bundle: #bundle) }
        return "\(square.name), \(name(piece))"
    }

    /// A legal move in words, such as "Bishop to d6, check". `position` is the one before it.
    public static func move(_ move: Move, in position: Position) -> String {
        var text: String
        if position.rookMove(castling: move) != nil {
            text = move.to.file == 6
                ? String(localized: "Castles kingside", bundle: #bundle)
                : String(localized: "Castles queenside", bundle: #bundle)
        } else {
            let mover = position.piece(on: move.from).map { name($0.kind) } ?? ""
            let capitalized = mover.prefix(1).uppercased() + mover.dropFirst()
            text = position.capturedSquare(by: move) == nil
                ? String(localized: "\(capitalized) to \(move.to.name)", bundle: #bundle)
                : String(localized: "\(capitalized) takes \(move.to.name)", bundle: #bundle)
            if let kind = move.promotion { text += ", \(name(kind))" }
        }
        let next = position.applying(move)
        if next.isCheck {
            text += next.legalMoves().isEmpty
                ? String(localized: ", checkmate", bundle: #bundle)
                : String(localized: ", check", bundle: #bundle)
        }
        return text
    }
}
