#if MATEO_TEST
import BoardUI
import SwiftUI

/// The test screen of milestone 2: the board follows along on the other device. Not part of the finished app.
struct DeviceTrialScreen: View {
    var close: (() -> Void)?
    @Bindable private var trial = DeviceTrial.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize > .large {
                ScrollView { content }
            } else {
                content // no scroll view, which would take the board's touches
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageBackground())
        .foregroundStyle(Theme.text(scheme))
        .onChange(of: trial.board.game.moves) { trial.boardChanged() }
        .task { trial.begin() }
    }

    private var content: some View {
        VStack(spacing: 12) {
            HStack {
                Text(verbatim: "Devices").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                if let close {
                    Button(action: close) { Text(verbatim: "Close").frame(minWidth: 44, minHeight: 44) }
                        .accessibilityIdentifier("close-devices")
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                line("Other device's key", trial.keyStatus)
                line("Wi-Fi network", trial.wifi)
                line("Link", "\(trial.linkStatus). Sent \(trial.linkMoves.sent), received \(trial.linkMoves.received)")
                line("Link times", trial.linkTimes)
                line("iCloud", "\(trial.cloudStatus). Sent \(trial.cloudMoves.sent), received \(trial.cloudMoves.received)")
                line("iCloud times", trial.cloudTimes)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Picker(selection: $trial.shown) {
                ForEach(DeviceTrial.Carrier.allCases) { Text(verbatim: $0.rawValue).tag($0) }
            } label: {
                Text(verbatim: "Board follows")
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("carrier")
            BoardView(controller: trial.board)
                .frame(maxWidth: 420)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons }
                VStack(spacing: 8) { buttons }
            }
        }
        .padding()
    }

    @ViewBuilder private var buttons: some View {
        Button { trial.setLinkRun(!trial.linkRunning) } label: {
            Text(verbatim: trial.linkRunning ? "Stop the link" : "Run the link").frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(ActionStyle())
        .accessibilityIdentifier("run-link")
        Button { trial.setCloudRun(!trial.cloudRunning) } label: {
            Text(verbatim: trial.cloudRunning ? "Stop iCloud" : "Run iCloud").frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(ActionStyle())
        .accessibilityIdentifier("run-cloud")
    }

    private func line(_ name: String, _ value: String) -> some View {
        Text(verbatim: "\(name): \(value)")
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Notes the pushes iCloud sends, to see whether changes are announced.
#if os(macOS)
final class TrialDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        DeviceTrial.shared.pushed()
    }
}
#else
final class TrialDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        DeviceTrial.shared.pushed()
        return .newData
    }
}
#endif
#endif
