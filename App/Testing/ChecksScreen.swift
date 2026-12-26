#if MATEO_TEST && os(iOS)
import SwiftUI

/// The board for two with the test version's checks, over the app itself.
struct ChecksScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model = BoardModel()

    var body: some View {
        VStack(spacing: 0) {
            Button { dismiss() } label: { Text(verbatim: "Close").padding(10).contentShape(.rect) }
                .frame(maxWidth: .infinity, alignment: .leading)
            BoardScreen(model: model)
        }
        .background(PageBackground())
    }
}
#endif
