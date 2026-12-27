import ChessCore
import SwiftUI

/// The standing pieces.
struct PiecesLayer: View {
    let geometry: BoardGeometry
    let palette: BoardPalette
    let pieces: [PieceTokens.Token]
    let selected: Square?
    /// The piece that is in the air, drawn elsewhere.
    let dragged: Square?
    let beatenKing: Square?
    let movedTo: Square?
    let slide: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = geometry.squareSize
        ZStack {
            ForEach(standing) { token in
                let lifted = token.square == selected
                Group {
                    if token.square == beatenKing {
                        BeatenKing(piece: token.piece, palette: palette)
                    } else {
                        PieceGlyph(token.piece, palette: palette).equatable()
                            .offset(y: lifted ? -size * 0.1 : 0)
                            .background {
                                if lifted { PieceSilhouette(kind: token.piece.kind).offset(x: size * 0.07, y: size * 0.02) }
                            }
                    }
                }
                .frame(width: size, height: size)
                .position(geometry.center(of: token.square))
                // Nearer rows stand in front of farther ones, and the piece that just moved above all.
                .zIndex(token.square == movedTo ? 9 : Double(geometry.place(of: token.square).row))
                .id(identity(token))
                .transition(.opacity)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .animation(.easeOut(duration: Motion.lift), value: selected)
        // With Reduce Motion a piece fades out where it was and in where it goes, instead of sliding.
        .animation(reduceMotion ? .easeInOut(duration: Motion.fade) : .easeOut(duration: slide), value: pieces.map(\.square))
    }

    private var standing: [PieceTokens.Token] { pieces.filter { $0.square != dragged } }

    private func identity(_ token: PieceTokens.Token) -> Int {
        reduceMotion ? token.id * 64 + token.square.index : token.id
    }
}

/// The king topples onto its side. With Reduce Motion it is simply shown lying.
struct BeatenKing: View {
    let piece: Piece
    let palette: BoardPalette
    @State private var fallen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let lying = fallen || reduceMotion
            PieceGlyph(piece, palette: palette).equatable()
                .rotationEffect(.degrees(lying ? 90 : 0))
                .scaleEffect(lying ? 0.86 : 1) // clear of the letters along the edge
                // Lying, it rests on the line it stood on.
                .offset(y: lying ? proxy.size.height * 0.14 : 0)
                .animation(reduceMotion ? nil : .easeIn(duration: Motion.topple), value: fallen)
        }
        .onAppear { fallen = true }
    }
}

/// The piece under the finger or pointer. It alone follows every movement.
struct FloatingPiece: View {
    let controller: BoardController
    let geometry: BoardGeometry
    let palette: BoardPalette

    #if os(iOS)
    private let lift: CGFloat = 0.9 // clear of the finger
    private let grown: CGFloat = 1.5
    #else
    private let lift: CGFloat = 0.15
    private let grown: CGFloat = 1.15
    #endif

    var body: some View {
        if let drag = controller.drag, let piece = controller.game.position.piece(on: drag.from) {
            let size = geometry.squareSize, art = size * grown
            let location = controller.dragLocation
            PieceGlyph(piece, palette: palette).equatable()
                .background { PieceSilhouette(kind: piece.kind).offset(x: size * 0.14, y: size * 0.18) }
                .frame(width: art, height: art)
                .position(x: location.x, y: location.y - size * lift)
                .allowsHitTesting(false)
        }
    }
}
