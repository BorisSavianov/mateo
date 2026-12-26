import BoardUI
import ChessCore
import SwiftUI

/// The board with a tray for each side, and the few things you can do to it.
struct BoardScreen: View {
    @Bindable var model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How tall the board is where the trays stand beside it, so that they can be level with it.
    @State private var boardHeight: CGFloat?

    private var bottom: Side { model.board.flipped ? .black : .white }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PageBackground())
            #if MATEO_TEST
            .measuredIfAsked(model)
            #endif
            .confirmationDialog("Start again?", isPresented: $model.confirmingRestart, titleVisibility: .visible) {
                Button("Start again", role: .destructive) { model.board.restart() }
                    .accessibilityIdentifier("confirm-start-again")
            } message: {
                Text("The moves on this board are not saved.")
            }
    }

    #if os(macOS)
    private var content: some View {
        HStack(spacing: 32) {
            // The board takes what the column does not need: about 530 points in the smallest window.
            BoardView(controller: model.board, style: .framed)
                .layoutPriority(1)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
            VStack(spacing: 14) {
                tray(bottom.opposite, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
                Spacer(minLength: 0)
                tray(bottom, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
                ActionBar(model: model)
            }
            .frame(minWidth: 336, maxWidth: 420)
            .frame(height: boardHeight) // level with the board's top and bottom
        }
        .padding(EdgeInsets(top: 40, leading: 36, bottom: 30, trailing: 36))
    }
    #else
    private var content: some View {
        // The space decides the layout, so it holds on every screen, both ways round and on a fold.
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 16) {
                    // The board first, so that on an open iPhone Duo it takes the height rather than half the width.
                    BoardView(controller: model.board)
                        .layoutPriority(1)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                    Group {
                        if typeSize.isAccessibilitySize {
                            ScrollView { sideColumn }
                        } else if typeSize > .large {
                            ViewThatFits(in: .vertical) {
                                sideColumn
                                ScrollView { sideColumn }
                            }
                        } else {
                            sideColumn
                        }
                    }
                    // Narrow enough to leave a closed iPhone Duo's squares their 44 points.
                    .frame(minWidth: 210)
                    .frame(height: boardHeight) // level with the board's top and bottom
                }
                .padding(.vertical, 8)
                .padding(.trailing, 8)
                .frame(maxHeight: .infinity) // in the middle, where the width stops the board short of the height
            } else if typeSize.isAccessibilitySize {
                // Very large words may not fit beside a full-width board, so the screen scrolls.
                ScrollView { portrait }
            } else if typeSize > .large {
                // Larger words may not fit under a full-width board. Then the screen scrolls, so that
                // the board keeps its size.
                ViewThatFits(in: .vertical) {
                    portrait.frame(maxHeight: .infinity)
                    ScrollView { portrait }
                }
            } else {
                portrait.frame(maxHeight: .infinity)
            }
        }
    }

    private var sideColumn: some View {
        VStack(spacing: 12) {
            tray(bottom.opposite, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
            Spacer(minLength: 0)
            ActionBar(model: model)
            Spacer(minLength: 0)
            tray(bottom, boardEdge: nil).clipShape(.rect(cornerRadius: 14))
        }
    }

    private var portrait: some View {
        VStack(spacing: 0) {
            tray(bottom.opposite, boardEdge: .bottom)
            BoardView(controller: model.board)
                .layoutPriority(1)
            tray(bottom, boardEdge: .top)
            ActionBar(model: model)
                .padding(.top, 12)
        }
    }
    #endif

    private func tray(_ side: Side, boardEdge: VerticalEdge?) -> Tray {
        let game = model.board.game
        return Tray(side: side,
                    status: StatusWording.status(for: side, in: game, lastMove: model.board.announcement?.text),
                    captured: game.captured(by: side),
                    active: game.outcome == nil && game.position.sideToMove == side,
                    boardEdge: boardEdge)
    }
}
