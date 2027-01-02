import BoardUI
import GroupActivities
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Playing a friend: the way into a call, and once you're in one, the same screens as between your devices.
struct FriendScreen: View {
    let app: AppModel
    @Bindable var friend: FriendModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let link = friend.link {
            LinkScreen(app: app, link: link).id(ObjectIdentifier(link))
        } else {
            way
                .sheet(item: $friend.asksWhom) { FriendSharingSheet(activity: $0) }
        }
    }

    private var way: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: "Play a friend")) { app.closeLink() }
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    if let note = friend.note { Text(verbatim: note).accessibilityIdentifier("link-note") }
                    Text("Play over FaceTime: you each move on your own screen, and your friend needs Mateo too.")
                    Text("The moves go through SharePlay. The game is kept for you both, and it isn't rated.").foregroundStyle(.soft)
                    if !typeSize.isAccessibilitySize { startButton }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Space.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ruledWhileMore()
            // With the largest words it is held at the bottom, in view before anything is read.
            if typeSize.isAccessibilitySize { startButton.padding(.vertical, Space.xs) }
        }
        .foregroundStyle(.ink)
        .frame(maxWidth: 560)
        #if os(iOS)
        .padding(.horizontal, Space.l)
        #endif
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var startButton: some View {
        Button { friend.start() } label: { Text("Start SharePlay").lineLimit(1).minimumScaleFactor(0.5) }
            .buttonStyle(MainButton())
            .disabled(friend.isStarting)
            .accessibilityIdentifier("start-shareplay")
    }
}

/// In place of the system's sheet, should it refuse to open.
private struct SharingUnavailable: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Space.l) {
            Text("SharePlay isn't available just now.")
            Button("Close") { dismiss() }.buttonStyle(QuietButton())
        }
        .padding(Space.xl)
    }
}

/// The system's own sheet for choosing whom to call, which starts SharePlay with them.
#if os(iOS)
private struct FriendSharingSheet: UIViewControllerRepresentable {
    let activity: FriendActivity

    func makeUIViewController(context: Context) -> UIViewController {
        (try? GroupActivitySharingController(activity)) ?? UIHostingController(rootView: SharingUnavailable())
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}
#else
private struct FriendSharingSheet: NSViewControllerRepresentable {
    let activity: FriendActivity

    func makeNSViewController(context: Context) -> NSViewController {
        (try? GroupActivitySharingController(activity)) ?? NSHostingController(rootView: SharingUnavailable())
    }

    func updateNSViewController(_ controller: NSViewController, context: Context) {}
}
#endif
