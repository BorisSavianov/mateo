#if MATEO_TEST && os(iOS)
import SwiftUI

/// The checks only the test version has.
struct TestMenu: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme
    @State private var check: Check?

    private enum Check: String, Identifiable {
        case pieces, drag
        var id: Self { self }
    }

    var body: some View {
        Menu {
            Button { check = .pieces } label: { Text(verbatim: "Piece check") }
            Button { check = .drag } label: { Text(verbatim: "Drag check") }
        } label: {
            ActionLabel(title: "Checks", symbol: "checklist")
                .foregroundStyle(Theme.text(scheme))
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(.rect)
        }
        .accessibilityIdentifier("checks")
        .fullScreenCover(item: $check) { check in
            switch check {
            case .pieces: PieceCheckScreen()
            case .drag: DragCheckScreen()
            }
        }
    }
}
#endif
