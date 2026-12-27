import SwiftUI

/// A ruler with a brass needle. You drag along it, press an end, or use the arrows.
struct Ruler: View {
    /// How many marks there are, and where the needle stands, from 0 to `count`.
    let count: Int
    let place: Int
    /// Every so many marks one is tall.
    let tallEvery: Int
    /// Faint marks after the last one, for what is still to come.
    var ahead = 0
    let move: (Int) -> Void

    @Environment(\.colorScheme) private var scheme
    @GestureState private var firstShown: CGFloat?

    static let spacing: CGFloat = 10

    /// The first mark in view, so that a long ruler moves along under the needle.
    static func offset(place: Int, count: Int, width: CGFloat, spacing: CGFloat) -> CGFloat {
        let fits = width / spacing
        guard CGFloat(count) > fits else { return 0 }
        return min(max(CGFloat(place) - fits / 2, 0), CGFloat(count) - fits)
    }

    var body: some View {
        GeometryReader { proxy in
            let inset: CGFloat = 8, width = proxy.size.width - 2 * inset, all = count + ahead
            // A short ruler is spread over the width when it has nothing ahead, as the strength is.
            let spacing = ahead == 0 ? max(width / CGFloat(max(all, 1)), Self.spacing) : Self.spacing
            let first = firstShown ?? Self.offset(place: place, count: all, width: width, spacing: spacing)
            Canvas { context, size in
                let middle = size.height / 2 + 4
                for mark in 0...all {
                    let x = inset + (CGFloat(mark) - first) * spacing
                    guard x >= 0, x <= size.width else { continue }
                    let tall = mark.isMultiple(of: tallEvery), future = mark > count
                    let height: CGFloat = future ? 7 : tall ? 24 : 15
                    context.fill(Path(roundedRect: CGRect(x: x - 1, y: middle - height / 2, width: 2, height: height), cornerRadius: 1),
                                 with: .color(Theme.mark(scheme, strong: tall && !future).opacity(future ? 0.45 : 1)))
                }
                let x = inset + (CGFloat(place) - first) * spacing, brass = GraphicsContext.Shading.color(Theme.brassLine(scheme))
                context.fill(Path(roundedRect: CGRect(x: x - 1.5, y: middle - 18, width: 3, height: 36), cornerRadius: 1.5), with: brass)
                context.fill(Path { path in
                    path.addLines([CGPoint(x: x, y: middle - 25), CGPoint(x: x + 5, y: middle - 20), CGPoint(x: x, y: middle - 15), CGPoint(x: x - 5, y: middle - 20)])
                }, with: brass)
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
        .frame(height: 58)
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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            arrow("chevron.left", "Previous move", id: "previous-move", -1).disabled(place == 0)
            Ruler(count: count, place: place, tallEvery: 2, ahead: ahead, move: look)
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
            Image(systemName: symbol).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .foregroundStyle(Theme.text(scheme))
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier(id)
    }
}

extension GameRuler {
    init(game: GameModel) {
        self.init(count: game.game.moves.count, place: game.place, lastMove: game.lastMove, ahead: 6) { game.look(at: $0) }
    }
}
