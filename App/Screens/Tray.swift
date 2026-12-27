import BoardUI
import ChessCore
import SwiftUI

/// One side's strip: who it is, what is happening, and what they have taken. Lit when it is their turn.
struct Tray: View {
    let side: Side
    let status: String
    let captured: [PieceKind]
    let active: Bool
    /// The edge that touches the board. The brass line there marks the side to move, or how much time is left.
    let boardEdge: VerticalEdge?
    /// nil is the side's own name.
    var name: String?
    var clock: GameClock?
    /// Slimmer, on a small screen.
    var slim = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        HStack(spacing: 12) {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: spoken))
                .accessibilityIdentifier("tray-\(side == .white ? "white" : "black")")
            if let clock { ClockFace(clock: clock, side: side, active: active) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, slim ? 6 : 10)
        .frame(maxWidth: .infinity, minHeight: slim ? 62 : 70)
        // Only the colour and the line fade. Animating the words too would redraw them on every frame.
        .background {
            Rectangle().fill(fill).animation(.easeInOut(duration: 0.35), value: active)
        }
        .overlay(alignment: boardEdge == .top ? .top : .bottom) {
            if boardEdge != nil { TimeLine(clock: clock, side: side, active: active) }
        }
    }

    @ViewBuilder private var content: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) { title; words }
                    .frame(maxWidth: .infinity, alignment: .leading)
                if clock == nil { taken(height: 40) } // in a game they are under More
            }
        } else {
            // As drawn, the taken pieces stand beside the words. When they would squeeze the words,
            // they move up beside the name, and the words get a line of their own.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) { title; words }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    taken(height: 40)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        title.fixedSize()
                        Spacer(minLength: 0)
                        taken(height: 28)
                    }
                    words
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var title: some View {
        Text(verbatim: name ?? StatusWording.name(side))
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
        var parts = [name ?? StatusWording.name(side), status]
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

/// One side's clock. Only this and the line redraw while it runs.
struct ClockFace: View {
    let clock: GameClock
    let side: Side
    let active: Bool

    var body: some View {
        if let reading = clock.frame(side) {
            ClockDigits(text: reading.room, active: active).hidden()
                .overlay(alignment: .trailing) { RunningDigits(clock: clock, side: side, active: active) }
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(StatusWording.name(side))'s clock"))
                .accessibilityValue(Text(verbatim: reading.spoken))
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("clock-\(side == .white ? "white" : "black")")
        }
    }
}

/// The only part that redraws ten times a second.
private struct RunningDigits: View {
    let clock: GameClock
    let side: Side
    let active: Bool

    var body: some View {
        if let text = clock[side]?.text { ClockDigits(text: text, active: active) }
    }
}

private struct ClockDigits: View {
    let text: String
    let active: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        Text(verbatim: text)
            .font(.custom(Lettering.face(weight), size: 38, relativeTo: .largeTitle))
            .foregroundStyle(active ? Theme.text(scheme) : Theme.secondary(scheme))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// The brass line between a tray and the board: with a clock it shows the time that is left.
struct TimeLine: View {
    let clock: GameClock?
    let side: Side
    let active: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let reading = clock?.frame(side) {
            Rectangle().fill(Color.black.opacity(scheme == .dark ? 0.6 : 0.25))
                .overlay(alignment: .leading) {
                    Rectangle().fill(Theme.brassLine(scheme).opacity(active ? 1 : 0.45))
                        .scaleEffect(x: reading.share, anchor: .leading)
                }
                .frame(height: 3)
        } else {
            Rectangle().fill(Theme.brassLine(scheme)).frame(height: 3)
                .opacity(active ? 1 : 0)
                .animation(.easeInOut(duration: 0.35), value: active)
        }
    }
}
