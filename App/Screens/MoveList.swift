import BoardUI
import SwiftUI

/// The moves in pairs. Pressing one shows the position after it.
struct MoveList: View {
    let game: GameModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    private struct Pair: Identifiable {
        let id: Int
        let moves: [(place: Int, text: String)]
    }

    private var pairs: [Pair] {
        stride(from: 0, to: game.moves.count, by: 2).map { first in
            Pair(id: first / 2 + 1, moves: (first..<min(first + 2, game.moves.count)).map { ($0 + 1, game.moves[$0]) })
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(pairs) { pair in
                        HStack(spacing: 8) {
                            Text(verbatim: "\(pair.id)").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                                .frame(width: 34, alignment: .leading)
                            ForEach(pair.moves, id: \.place) { move in cell(move.place, move.text) }
                            if pair.moves.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                        }
                        .id(pair.id)
                    }
                }
                .padding(.vertical, 4)
            }
            .onChange(of: game.place, initial: true) { _, place in reader.scrollTo((place + 1) / 2) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Moves"))
    }

    private func cell(_ place: Int, _ text: String) -> some View {
        let shown = place == game.place
        return Button { game.look(at: place) } label: {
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
