#if MATEO_TEST
import BoardUI
import SwiftUI

/// The analysis board on its own, without the way through Games.
struct TestScreen: View {
    let app: AppModel

    var body: some View {
        AnalysisScreen(app: app)
            #if os(macOS)
            .padding(24)
            #else
            .padding(.horizontal, 12)
            #endif
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageBackground())
        .environment(\.boardHighContrast, app.highContrast)
        .environment(\.boardHaptics, app.haptics)
        .task { await app.open() }
    }
}
#endif
