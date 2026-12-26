import BoardUI
import ChessCore
import SwiftUI

/// One side's strip: who it is, what is happening, and what they have taken. Lit when it is their turn.
struct Tray: View {
    let side: Side
    let status: String
    let captured: [PieceKind]
    let active: Bool
    /// The edge that touches the board, where the brass line marks the side to move.
    let boardEdge: VerticalEdge?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        content
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 70)
        // Only the colour and the line fade. Animating the words too would redraw them on every frame.
        .background {
            Rectangle().fill(fill).animation(.easeInOut(duration: 0.35), value: active)
        }
        .overlay(alignment: boardEdge == .top ? .top : .bottom) {
            Rectangle().fill(Theme.brassLine(scheme)).frame(height: 3)
                .opacity(active && boardEdge != nil ? 1 : 0)
                .animation(.easeInOut(duration: 0.35), value: active)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityIdentifier("tray-\(side == .white ? "white" : "black")")
    }

    @ViewBuilder private var content: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) { name; words }
                    .frame(maxWidth: .infinity, alignment: .leading)
                taken(height: 40)
            }
        } else {
            // As drawn, the taken pieces stand beside the words. When they would squeeze the words,
            // they move up beside the name, and the words get a line of their own.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) { name; words }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    taken(height: 40)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        name.fixedSize()
                        Spacer(minLength: 0)
                        taken(height: 28)
                    }
                    words
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var name: some View {
        Text(StatusWording.name(side))
            .font(.custom(Lettering.face(weight), size: 23, relativeTo: .title3))
            .foregroundStyle(Theme.text(scheme))
    }

    @ViewBuilder private var words: some View {
        if status.isEmpty {
            Text(verbatim: " ").font(.subheadline).hidden() // only holds the tray's height
        } else {
            Text(status)
                .font(.subheadline)
                .foregroundStyle(statusColor)
        }
    }

    private func taken(height: CGFloat) -> some View {
        // Each piece overlaps the next, and more so where room is short.
        HStack(spacing: 0) {
            ForEach(Array(captured.enumerated()), id: \.offset) { _, kind in
                // The image has room for a shadow around the piece, so it is drawn larger than its place.
                PieceImage(Piece(side: side.opposite, kind: kind))
                    .frame(width: 60, height: 60)
                    .frame(minWidth: 9, maxWidth: 15)
                    .frame(height: height)
            }
        }
        .accessibilityHidden(true)
    }

    private var spoken: String {
        var parts = [StatusWording.name(side), status]
        if !captured.isEmpty {
            parts.append(String(localized: "taken: \(captured.map(BoardWording.name).formatted(.list(type: .and)))"))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var statusColor: Color {
        active ? Theme.activeStatus(scheme) : Theme.secondary(scheme)
    }

    private var fill: LinearGradient {
        LinearGradient(colors: Theme.tray(lit: active, scheme), startPoint: .leading, endPoint: .trailing)
    }
}
