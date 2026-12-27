#if MATEO_TEST
import BoardUI
import SwiftUI

/// Games or the analysis board on its own, as the tests and pictures see them until the app has tabs.
struct TestScreen: View {
    let app: AppModel
    let name: String

    var body: some View {
        Group {
            if name == "analysis" {
                AnalysisScreen(app: app)
                    #if os(macOS)
                    .padding(24)
                    #else
                    .padding(.horizontal, 12)
                    #endif
            } else {
                GamesScreen(app: app)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageBackground())
        .environment(\.boardHighContrast, app.highContrast)
        .environment(\.boardHaptics, app.haptics)
        .task { await app.open() }
    }
}
#endif
