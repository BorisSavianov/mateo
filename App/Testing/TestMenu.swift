#if MATEO_TEST && os(iOS)
import SwiftUI

/// Extra things only the test version can do. Filled in with the checks and the measurement.
struct TestMenu: View {
    let model: AppModel

    var body: some View { EmptyView() }
}
#endif
