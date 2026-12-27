import BoardUI
import ChessCore
import Review
import SwiftUI

/// Why a move was good or bad, with the numbers that are on the board too.
struct ExplanationText: View {
    let explanation: Explanation
    let answered: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: explanation.summary).accessibilityIdentifier("reason")
            ForEach(Array(explanation.shown(answered: answered).points.enumerated()), id: \.offset) { index, point in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: "\(index + 1)")
                        .font(.custom(Lettering.face(weight), size: 17, relativeTo: .body))
                        .foregroundStyle(Color(red: 0.16, green: 0.08, blue: 0.12))
                        .frame(minWidth: 26, minHeight: 26)
                        .background(Color(red: 0.98, green: 0.95, blue: 0.89), in: .rect(cornerRadius: 6))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                    Text(verbatim: point)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("point-\(index + 1)")
            }
        }
        .foregroundStyle(Theme.text(scheme))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Lines from the engine, each with its score. Pointing at one shows its first move, and pressing it plays it.
struct LineList: View {
    let title: LocalizedStringKey
    let lines: [ScoredLine]
    let start: Position
    /// How many half-moves of a line are written.
    var length = 6
    /// Where there's little room, a line that's too long ends in dots.
    var oneRow = false
    /// The first move of the line the pointer is over, or nil when it leaves.
    var point: (Move?) -> Void = { _ in }
    let play: ([Move]) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: oneRow ? 0 : 4) {
            Text(title).font(.subheadline).foregroundStyle(Theme.secondary(scheme)).accessibilityAddTraits(.isHeader)
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Button { play(line.moves) } label: { row(line) }
                    .buttonStyle(.plain)
                    .onHover { point($0 ? line.moves.first : nil) }
                    .accessibilityHint(Text("Plays the line on the board"))
                    .accessibilityIdentifier("line-\(index + 1)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("best-lines")
    }

    private func row(_ line: ScoredLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: ReviewWording.score(line.score))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(scheme == .dark ? Color.black : .white)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .frame(minWidth: 52)
                .background(Theme.text(scheme), in: .rect(cornerRadius: 6))
            Text(verbatim: ReviewWording.line(Array(line.moves.prefix(length)), from: start))
                .font(.subheadline)
                .lineLimit(oneRow ? 1 : nil)
                .multilineTextAlignment(.leading)
                .foregroundStyle(Theme.text(scheme))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: oneRow ? 30 : 34)
        .contentShape(.rect)
    }
}

/// The engine's lines for a position that no review has searched, while they're searched and after.
struct EngineLinesView: View {
    let title: LocalizedStringKey
    let engine: EngineLines
    var oneRow = false
    var point: (Move?) -> Void = { _ in }
    let play: ([Move], Position) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch engine.state {
        case .off: EmptyView()
        case .over: words("The game is over here.")
        case .failed: words("The engine couldn't start.")
        case .searching: words("Looking for the best moves…")
        case .found(let lines):
            if let position = engine.position {
                LineList(title: title, lines: lines, start: position, oneRow: oneRow, point: point) { play($0, position) }
            }
        }
    }

    private func words(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Theme.secondary(scheme)).accessibilityIdentifier("engine-state")
            // As tall as the title and the three lines that follow, so that nothing jumps.
            .frame(maxWidth: .infinity, minHeight: oneRow ? 110 : 134, alignment: .topLeading)
    }
}

/// One of your lines under the move it replaces. Pressing a move shows the position after it.
struct VariationRow: View {
    let row: LineWalk.Row
    /// The position the row starts from.
    let start: Position
    /// The moves that lead to what the board shows.
    let path: [Move]
    let go: ([Move]) -> Void
    let remove: ([Move]) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    private struct Word: Identifiable {
        let id: Int
        let text: String
        let path: [Move]
    }

    private var words: [Word] {
        var position = start
        return row.moves.enumerated().map { index, move in
            let number = index == 0 || position.sideToMove == .white ? ReviewWording.number(before: position) : ""
            defer { position = position.applying(move) }
            return Word(id: index, text: number + position.san(for: move), path: row.before + row.moves.prefix(index + 1))
        }
    }

    var body: some View {
        WrappingRow(spacing: 2) {
            ForEach(words) { word in
                let shown = word.path == path
                Button { go(word.path) } label: {
                    Text(verbatim: word.text)
                        .font(.custom(Lettering.face(weight), size: 15, relativeTo: .subheadline))
                        .foregroundStyle(shown ? .white : Theme.text(scheme))
                        .padding(.horizontal, 6)
                        .frame(minHeight: 32)
                        .background(shown ? Theme.main(scheme) : .clear, in: .rect(cornerRadius: 6))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(shown ? .isSelected : [])
                .contextMenu { Button("Remove from here", systemImage: "trash", role: .destructive) { remove(word.path) } }
                .accessibilityAction(named: Text("Remove from here")) { remove(word.path) }
            }
        }
        .padding(.leading, 8)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.brassLine(scheme)).frame(width: 2) }
        .padding(.leading, 42 + CGFloat(row.depth) * 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Your line"))
    }
}

/// Words one after the other, on as many rows as they need.
struct WrappingRow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let places = places(in: proposal.width ?? .infinity, subviews)
        return CGSize(width: places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (view, place) in zip(subviews, places(in: bounds.width, subviews)) {
            view.place(at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), proposal: ProposedViewSize(place.size))
        }
    }

    private func places(in width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, tallest: CGFloat = 0
        return subviews.map { view in
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += tallest
                tallest = 0
            }
            defer {
                x += size.width + spacing
                tallest = max(tallest, size.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
