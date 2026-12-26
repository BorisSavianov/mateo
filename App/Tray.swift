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

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(StatusWording.name(side))
                    .font(.custom("Futura-Medium", size: 23, relativeTo: .title3))
                    .foregroundStyle(Theme.text(scheme))
                Text(status.isEmpty ? " " : status)
                    .font(.subheadline)
                    .foregroundStyle(statusColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: -9) {
                // The image has room for a shadow around the piece, so it is drawn larger than its place.
                ForEach(Array(captured.enumerated()), id: \.offset) { _, kind in
                    PieceImage(Piece(side: side.opposite, kind: kind))
                        .frame(width: 60, height: 60)
                        .frame(width: 24, height: 40)
                }
            }
            .accessibilityHidden(true)
        }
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
