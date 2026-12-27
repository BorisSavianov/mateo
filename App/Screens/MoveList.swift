import BoardUI
import ChessCore
import Review
import SwiftUI

/// The moves in pairs. Pressing one shows the position after it.
struct MoveList: View {
    /// Each half-move as it's written.
    let moves: [String]
    /// The position shown, after so many half-moves.
    let place: Int
    /// In a review, the pin of each labelled half-move, counted from 1.
    var pins: [Int: MoveLabel] = [:]
    /// Who made the first move, and its number.
    var first = Side.white
    var number = 1
    /// In a review, the lines of your own beside the game.
    var walk: LineWalk?
    /// Off where the screen around the list scrolls.
    var scrolls = true
    let look: (Int) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    private struct Pair: Identifiable {
        let id: Int
        /// Nil where the game began with the other side's move.
        let moves: [(place: Int, text: String)?]
    }

    private var pairs: [Pair] {
        let gap = first == .white ? 0 : 1
        let cells = Array(repeating: nil, count: gap) + moves.enumerated().map { Optional((place: $0.offset + 1, text: $0.element)) }
        return stride(from: 0, to: cells.count, by: 2).map { start in
            Pair(id: number + start / 2, moves: Array(cells[start..<min(start + 2, cells.count)]))
        }
    }

    var body: some View {
        Group {
            if scrolls {
                ScrollViewReader { reader in
                    ScrollView { rows }
                        .onChange(of: place, initial: true) { _, place in
                            reader.scrollTo(number + (place + (first == .white ? 0 : 1) - 1) / 2)
                        }
                        // Your line stands under the move it replaces, so it comes into view by itself.
                        .onChange(of: shownRow) { _, row in if let row { reader.scrollTo(row, anchor: .center) } }
                }
            } else {
                rows
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Moves"))
    }

    /// The line of your own that holds what the board shows.
    private var shownRow: [Move]? {
        guard let walk, walk.isInBranch else { return nil }
        return walk.rows(at: walk.place).last { ($0.before + $0.moves).starts(with: walk.path) && walk.path.count > $0.before.count }?.id
    }

    private var rows: some View {
        LazyVStack(spacing: 2) {
            ForEach(pairs) { pair in
                HStack(spacing: 8) {
                    Text(verbatim: "\(pair.id)").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                        .frame(width: 34, alignment: .leading)
                    ForEach(0..<2, id: \.self) { column in
                        if column < pair.moves.count, let move = pair.moves[column] {
                            cell(move.place, move.text)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
                .id(pair.id)
                if let walk, !walk.variations.isEmpty {
                    ForEach(places(of: pair).flatMap { walk.rows(at: $0 - 1) }) { row in
                        VariationRow(row: row, start: row.before.reduce(walk.start) { $0.applying($1) }, path: walk.path,
                                     go: walk.go(along:), remove: walk.remove)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// The half-moves of a pair, and after the last move also the one that would follow.
    private func places(of pair: Pair) -> [Int] {
        let places = pair.moves.compactMap { $0?.place }
        return places.last == moves.count ? places + [moves.count + 1] : places
    }

    private func cell(_ at: Int, _ text: String) -> some View {
        let shown = at == place && walk?.isInBranch != true, pin = pins[at]
        return Button { look(at) } label: {
            HStack(spacing: 6) {
                Text(verbatim: text)
                    .font(.custom(Lettering.face(weight), size: 17, relativeTo: .body))
                    .foregroundStyle(shown ? .white : Theme.text(scheme))
                Spacer(minLength: 0)
                if let pin { Pin(label: pin, size: 18) }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            // In a review a row is tall enough to press.
            .frame(minHeight: pins.isEmpty ? nil : 36)
            .background(shown ? Theme.main(scheme) : .clear, in: .rect(cornerRadius: 6))
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityValue(Text(verbatim: pin.map { ReviewWording.name($0) } ?? ""))
        .accessibilityAddTraits(shown ? .isSelected : [])
    }
}

extension MoveList {
    /// The moves of a game that's on.
    init(game: GameModel) {
        self.init(moves: game.moves, place: game.place) { game.look(at: $0) }
    }
}
