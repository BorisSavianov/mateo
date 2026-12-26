import ChessCore
import SwiftUI

/// The standing pieces and their shadows. All shadows are drawn under all pieces.
struct PiecesLayer: View {
    let geometry: BoardGeometry
    let pieces: [PieceTokens.Token]
    let selected: Square?
    /// The piece that is in the air, drawn elsewhere.
    let dragged: Square?
    let beatenKing: Square?
    let movedTo: Square?
    let slide: Double
    let outlined: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = geometry.squareSize, art = size * PieceArt.scale
        ZStack {
            ForEach(standing) { token in
                let lifted = token.square == selected
                PieceArt.shadow(token.piece.kind)
                    .resizable()
                    .frame(width: art, height: art)
                    .scaleEffect(lifted ? 1.12 : 1, anchor: PieceArt.foot)
                    .offset(x: lifted ? size * 0.06 : 0)
                    .opacity(token.square == beatenKing ? 0 : 1)
                    .position(geometry.center(of: token.square))
                    .id(identity(token))
                    .transition(.opacity)
            }
            ForEach(standing) { token in
                Group {
                    if token.square == beatenKing {
                        BeatenKing(piece: token.piece, outlined: outlined)
                    } else {
                        PieceArt.image(token.piece, outlined: outlined).resizable()
                    }
                }
                .frame(width: art, height: art)
                .offset(y: token.square == selected ? -size * 0.14 : 0)
                .position(geometry.center(of: token.square))
                // Nearer rows stand in front of farther ones, and the piece that just moved above all.
                .zIndex(token.square == movedTo ? 9 : Double(geometry.place(of: token.square).row))
                .id(identity(token))
                .transition(.opacity)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .animation(.smooth(duration: 0.12), value: selected)
        // With Reduce Motion a piece fades out where it was and in where it goes, instead of sliding.
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: slide), value: pieces.map(\.square))
    }

    private var standing: [PieceTokens.Token] { pieces.filter { $0.square != dragged } }

    private func identity(_ token: PieceTokens.Token) -> Int {
        reduceMotion ? token.id * 64 + token.square.index : token.id
    }
}

/// The king tips over onto its side, in 0.6 seconds. With Reduce Motion it is simply shown lying.
struct BeatenKing: View {
    let piece: Piece
    let outlined: Bool
    @State private var fallen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            PieceArt.shadow(.king, lying: true).resizable()
                .opacity(fallen ? 1 : 0)
                .animation(reduceMotion ? nil : .easeIn(duration: 0.15).delay(0.45), value: fallen)
            PieceArt.image(piece, outlined: outlined).resizable()
                .rotationEffect(.degrees(fallen ? 84 : 0), anchor: PieceArt.foot)
                .animation(reduceMotion ? nil : .easeIn(duration: 0.5), value: fallen)
                .opacity(fallen ? 0 : 1)
                .animation(reduceMotion ? nil : .linear(duration: 0.12).delay(0.48), value: fallen)
            PieceArt.image(piece, outlined: outlined, lying: true).resizable()
                .opacity(fallen ? 1 : 0)
                .animation(reduceMotion ? nil : .linear(duration: 0.12).delay(0.48), value: fallen)
        }
        .onAppear { fallen = true }
    }
}

/// The piece under the finger or pointer. It alone follows every movement.
struct FloatingPiece: View {
    let controller: BoardController
    let geometry: BoardGeometry
    let outlined: Bool

    #if os(iOS)
    private let lift: CGFloat = 0.9 // clear of the finger
    #else
    private let lift: CGFloat = 0.15
    #endif

    var body: some View {
        if let drag = controller.drag, let piece = controller.game.position.piece(on: drag.from) {
            let size = geometry.squareSize, art = size * PieceArt.scale * 1.12
            let location = controller.dragLocation
            ZStack {
                PieceArt.shadow(piece.kind).resizable()
                    .offset(x: size * 0.1, y: size * 0.18)
                PieceArt.image(piece, outlined: outlined).resizable()
            }
            .frame(width: art, height: art)
            .position(x: location.x, y: location.y - size * lift)
            .allowsHitTesting(false)
        }
    }
}
