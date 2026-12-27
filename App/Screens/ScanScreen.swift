#if os(iOS)
import BoardUI
import Scanning
import SwiftUI

/// A photo of a real board becomes a position (F34). The app asks before it downloads what it needs for that (D-029).
struct ScanScreen: View {
    let app: AppModel
    let model: ScanModel
    let close: () -> Void

    var body: some View {
        Group {
            if let board = model.board {
                AnalysisScreen(app: app, model: board, restores: false, newPhoto: { Task { await model.again() } }, close: leave)
            } else {
                VStack(spacing: 8) {
                    ScreenHeader(title: String(localized: "Scan a board"), close: leave)
                    ScanStage(model: model)
                }
            }
        }
        .task { await model.open() }
        .onDisappear { model.close() }
    }

    private func leave() {
        model.close()
        close()
    }
}

private struct ScanStage: View {
    let model: ScanModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch model.stage {
        case .starting:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .offer:
            ScanOffer(agree: model.download, byHand: model.setUpByHand)
        case .downloading(let share):
            VStack(spacing: 16) {
                ProgressView(value: share) { Text("Downloading the scanning model") }.accessibilityIdentifier("download")
                Text("It's only downloaded once.").font(.subheadline)
            }
            .frame(maxWidth: 360, maxHeight: .infinity)
        case .stopped:
            ScanNote(title: "The download stopped", words: "Check your internet connection and the free space on this iPhone. The download is 23 MB.",
                     button: "Try again", press: model.download, byHand: model.setUpByHand)
        case .refused:
            ScanNote(title: "Mateo can't use the camera", words: "Scanning reads the position from a photo. You can allow the camera in Settings.",
                     button: "Open Settings", press: { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }, byHand: model.setUpByHand)
        case .broken:
            ScanNote(title: "The photo didn't work", words: "The camera or the scanning model isn't available right now.",
                     button: "Try again", press: { Task { await model.again() } }, byHand: model.setUpByHand)
        case .camera, .reading, .noBoard:
            Viewfinder(model: model)
        }
    }
}

/// What would be downloaded, from whom, and under which licence.
private struct ScanOffer: View {
    let agree: () -> Void
    let byHand: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Mateo can read the position on a real board from a photo. For this it needs ChessQ, a model by Joël Seytre that isn't part of Mateo.")
                Text("The download is 23 MB. After that, scanning works without internet, and your photos never leave this iPhone.")
                Text("ChessQ may be used for any noncommercial purpose, under the PolyForm Noncommercial License.")
                Link(destination: ScanModelFile.nano.license) {
                    Label("Read the license", systemImage: "arrow.up.right").frame(minHeight: 44)
                }
                .foregroundStyle(Theme.accent(scheme))
                Button("Agree and download", action: agree).buttonStyle(MainButton()).accessibilityIdentifier("agree")
                Button("Set up by hand", action: byHand).buttonStyle(QuietButton()).accessibilityIdentifier("by-hand")
            }
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// Something is missing, and how to go on.
private struct ScanNote: View {
    let title: LocalizedStringKey
    let words: LocalizedStringKey
    let button: LocalizedStringKey
    let press: () -> Void
    let byHand: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(title).font(.custom(Lettering.face(weight), size: 26, relativeTo: .title2)).accessibilityAddTraits(.isHeader)
                Text(words).foregroundStyle(Theme.secondary(scheme))
                Button(button, action: press).buttonStyle(MainButton()).accessibilityIdentifier("go-on")
                Button("Set up by hand", action: byHand).buttonStyle(QuietButton()).accessibilityIdentifier("by-hand")
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 400)
            .frame(maxWidth: .infinity)
            .padding(.top, 48)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The square to line up the board in. Held sideways, the button stands beside it.
private struct Viewfinder: View {
    let model: ScanModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 16) {
                    square
                    ScrollView { controls }.scrollBounceBehavior(.basedOnSize)
                }
            } else {
                ScrollView { VStack(spacing: 16) { square; controls } }.scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var square: some View {
        Color.black
            .aspectRatio(1, contentMode: .fit)
            .overlay { if let camera = model.camera as? LiveCamera { CameraPreview(camera: camera) } }
            .overlay { if model.stage == .reading { ProgressView().controlSize(.large).tint(.white) } }
            .clipShape(.rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.brassLine(scheme), lineWidth: 3) }
            .accessibilityElement()
            .accessibilityLabel(Text("Camera"))
            .accessibilityIdentifier("viewfinder")
    }

    private var controls: some View {
        VStack(spacing: 16) {
            Text(model.stage == .noBoard ? "No board found. Try again with the whole board in the picture."
                 : "Hold the iPhone above the board, so that the board fills the square.")
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("scan-line")
            Button("Take photo") { Task { await model.take() } }
                .buttonStyle(MainButton())
                .disabled(model.stage == .reading)
                .accessibilityIdentifier("take-photo")
            Button("Set up by hand", action: model.setUpByHand).buttonStyle(QuietButton()).accessibilityIdentifier("by-hand")
        }
        .onChange(of: model.stage) { _, stage in
            if stage == .noBoard { AccessibilityNotification.Announcement(String(localized: "No board found. Try again with the whole board in the picture.")).post() }
        }
    }
}
#endif
