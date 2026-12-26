import ChessCore
import SwiftUI

/// Names of the images made by Scripts/make-assets.swift, and how large to draw them.
enum PieceArt {
    /// The image is wider than its square, to leave room for the shadow.
    static let scale: CGFloat = 1.6
    /// Where the foot of a standing piece is, within the image.
    static let foot = UnitPoint(x: 0.5, y: 0.72)

    private static let letters: [PieceKind: String] = [.pawn: "p", .knight: "n", .bishop: "b", .rook: "r", .queen: "q", .king: "k"]

    static func image(_ piece: Piece, outlined: Bool, lying: Bool = false) -> Image {
        let name = (piece.side == .white ? "w" : "b") + letters[piece.kind]! + (lying ? "-lying" : "") + (outlined ? "-outline" : "")
        return Image(decorative: name, bundle: #bundle)
    }

    static func shadow(_ kind: PieceKind, lying: Bool = false) -> Image {
        Image(decorative: "s" + letters[kind]! + (lying ? "-lying" : ""), bundle: #bundle)
    }
}

/// One piece, for places off the board such as the trays of taken pieces.
public struct PieceImage: View {
    private let piece: Piece
    @Environment(\.colorSchemeContrast) private var contrast

    public init(_ piece: Piece) { self.piece = piece }

    public var body: some View {
        PieceArt.image(piece, outlined: contrast == .increased).resizable().scaledToFit()
    }
}
