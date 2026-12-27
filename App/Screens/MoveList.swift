import BoardUI
import SwiftUI

/// The moves in pairs. Pressing one shows the position after it.
struct MoveList: View {
    /// The moves in the usual notation.
    let moves: [String]
    /// Half-moves on the board.
    let place: Int
    /// The number of the first move, and whether Black made it.
    var firstNumber = 1
    var blackFirst = false
    let look: (Int) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    private struct Cell {
        let place: Int
        let text: String
    }

    private struct Pair: Identifiable {
        let id: Int
        let moves: [Cell?]
    }

    private var skipped: Int { blackFirst ? 1 : 0 }

    private var pairs: [Pair] {
        stride(from: 0, to: moves.count + skipped, by: 2).map { first in
            Pair(id: first / 2 + 1, moves: (first..<first + 2).map { column in
                let index = column - skipped
                return moves.indices.contains(index) ? Cell(place: index + 1, text: moves[index]) : nil
            })
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(pairs) { pair in
                        HStack(spacing: 8) {
                            Text(verbatim: "\(firstNumber + pair.id - 1)").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                                .frame(width: 34, alignment: .leading)
                            ForEach(0..<2, id: \.self) { column in
                                if let move = pair.moves[column] {
                                    cell(move.place, move.text)
                                } else {
                                    Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                                }
                            }
                        }
                        .id(pair.id)
                    }
                }
                .padding(.vertical, 4)
            }
            .onChange(of: place, initial: true) { _, place in reader.scrollTo((place + skipped + 1) / 2) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Moves"))
    }

    private func cell(_ place: Int, _ text: String) -> some View {
        let shown = place == self.place
        return Button { look(place) } label: {
            Text(verbatim: text)
                .font(.custom(Lettering.face(weight), size: 17, relativeTo: .body))
                .foregroundStyle(shown ? .white : Theme.text(scheme))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(shown ? Theme.main(scheme) : .clear, in: .rect(cornerRadius: 6))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(shown ? .isSelected : [])
    }
}

extension MoveList {
    init(game: GameModel) {
        self.init(moves: game.moves, place: game.place) { game.look(at: $0) }
    }
}
