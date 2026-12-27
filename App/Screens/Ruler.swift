import BoardUI
import SwiftUI

/// A ruler of moves with a solid marker. You drag along it, press an end, or use the arrows.
/// The marker is one piece: with a gap under its bar it would read as `!`, which means a strong move.
struct Ruler: View {
    /// How many marks there are, and where the marker stands, from 0 to `count`.
    let count: Int
    let place: Int
    /// Every so many marks one is tall.
    let tallEvery: Int
    /// Faint marks after the last one, for what is still to come.
    var ahead = 0
    let move: (Int) -> Void

    @GestureState private var firstShown: CGFloat?

    static let spacing: CGFloat = 10

    /// The first mark in view, so that a long ruler moves along under the marker.
    static func offset(place: Int, count: Int, width: CGFloat, spacing: CGFloat) -> CGFloat {
        let fits = width / spacing
        guard CGFloat(count) > fits else { return 0 }
        return min(max(CGFloat(place) - fits / 2, 0), CGFloat(count) - fits)
    }

    var body: some View {
        GeometryReader { proxy in
            let inset = Space.s, width = proxy.size.width - 2 * inset, all = count + ahead
            // A short ruler is spread over the width when it has nothing ahead, as the strength is.
            let spacing = ahead == 0 ? max(width / CGFloat(max(all, 1)), Self.spacing) : Self.spacing
            let first = firstShown ?? Self.offset(place: place, count: all, width: width, spacing: spacing)
            Canvas { context, size in
                let base = size.height - Space.m
                for mark in 0...all {
                    let x = inset + (CGFloat(mark) - first) * spacing
                    guard x >= 0, x <= size.width else { continue }
                    let tall = mark.isMultiple(of: tallEvery), future = mark > count
                    let height: CGFloat = future ? 5 : tall ? 18 : 11
                    context.fill(Path(CGRect(x: x - 1, y: base - height, width: 2, height: height)),
                                 with: .style(tall && !future ? Tone.ink : .soft))
                }
                let x = inset + (CGFloat(place) - first) * spacing
                context.fill(Path(CGRect(x: x - 2.5, y: base - 24, width: 5, height: 24)), with: .style(Tone.hot))
                context.fill(Path(CGRect(x: x - 6, y: base, width: 12, height: 8)), with: .style(Tone.hot))
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                // The marks stand still while a finger is on them.
                .updating($firstShown) { _, kept, _ in if kept == nil { kept = first } }
                .onChanged { value in
                    let from = firstShown ?? first
                    let mark = Int((from + (value.location.x - inset) / spacing).rounded())
                    let next = min(max(mark, 0), count)
                    if next != place { move(next) }
                })
        }
        .frame(height: Target.least)
    }
}

/// The ruler for looking back over a game, with an arrow at each end.
struct GameRuler: View {
    let count: Int
    let place: Int
    /// The move that led to the position shown, in words.
    let lastMove: String?
    /// Faint marks after the last one, for what is still to come.
    var ahead = 0
    let look: (Int) -> Void

    var body: some View {
        HStack(spacing: Space.xs) {
            arrow("chevron.left", "Previous move", id: "previous-move", -1).disabled(place == 0)
            // With no moves yet, faint marks still make it a ruler.
            Ruler(count: count, place: place, tallEvery: 2, ahead: count == 0 ? max(ahead, 40) : ahead, move: look)
                .accessibilityElement()
                .accessibilityLabel(Text("Moves"))
                .accessibilityValue(Text(verbatim: value))
                .accessibilityAdjustableAction { direction in step(direction == .increment ? 1 : -1) }
                .accessibilityIdentifier("ruler")
            arrow("chevron.right", "Next move", id: "next-move", 1).disabled(place >= count)
        }
    }

    private var value: String {
        guard let lastMove else { return String(localized: "Start of the game") }
        return String(localized: "Move \((place + 1) / 2), \(lastMove)")
    }

    private func step(_ moves: Int) { look(min(max(place + moves, 0), count)) }

    private func arrow(_ symbol: String, _ name: LocalizedStringKey, id: String, _ moves: Int) -> some View {
        Button { step(moves) } label: {
            Image(systemName: symbol).fontWeight(.heavy).frame(width: Target.least, height: Target.least).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .foregroundStyle(.ink)
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier(id)
    }
}

extension GameRuler {
    init(game: GameModel) {
        self.init(count: game.game.moves.count, place: game.place, lastMove: game.lastMove, ahead: 6) { game.look(at: $0) }
    }
}
