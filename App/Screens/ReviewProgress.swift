import Review
import SwiftUI

/// The words for how far a review has come.
extension ReviewModel {
    var progress: String {
        let move = (done + 1) / 2, of = (moveCount + 1) / 2
        switch state {
        case .loading: return String(localized: "Opening the review")
        case .finished: return String(localized: "Review finished")
        case .failed: return String(localized: "This game couldn't be reviewed. What was done is kept.")
        case .running:
            guard hasFirstPass else {
                return String(localized: "Move \(move) of \(of). Key moments appear on the graph as they're found, and you can open one now.")
            }
            return String(localized: "Looking closer at the key moments: \(figures.key.count) of \(review?.keyMoments.count ?? 0).")
        case .stopped(.game): return String(localized: "Paused while your game is on.")
        case .stopped(.hot):
            #if os(macOS)
            return String(localized: "Paused because your Mac is very hot.")
            #else
            return String(localized: "Paused because your iPhone is very hot.")
            #endif
        case .stopped: return String(localized: "Stopped at move \(move).")
        }
    }

    var slowNote: String? {
        guard isSlow, state == .running else { return nil }
        #if os(macOS)
        return String(localized: "Your Mac is hot, so this goes more slowly.")
        #else
        return String(localized: "Your iPhone is hot, so this goes more slowly.")
        #endif
    }
}

/// The button that stops a review, or goes on with it.
private struct StopOrContinue: View {
    let model: ReviewModel
    var main = false

    var body: some View {
        switch model.state {
        case .running:
            Button("Stop") { Task { await model.pause(.you) } }
                .buttonStyle(QuietButton())
                .accessibilityIdentifier("stop-review")
        case .stopped, .failed:
            if main {
                button.buttonStyle(MainButton())
            } else {
                button.buttonStyle(QuietButton())
            }
        case .loading, .finished:
            EmptyView()
        }
    }

    private var button: some View {
        Button(model.state == .failed ? "Try again" : "Continue") { model.resume() }
            .accessibilityIdentifier("continue-review")
    }
}

/// While the review is being worked out: the graph so far, what's happening, and what you can do.
struct ReviewProgress: View {
    let model: ReviewModel
    /// Opens a key moment that has been found.
    let open: (Int) -> Void
    /// Looks at everything that's there.
    let browse: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    AdvantageGraph(chances: model.chances, count: model.moveCount + 1, marks: model.moments, words: false)
                    Group {
                        Text(verbatim: model.progress).accessibilityIdentifier("review-progress")
                        if let note = model.slowNote { Text(verbatim: note) }
                    }
                    .foregroundStyle(Theme.text(scheme))
                    // Very large words leave no room for buttons that stand still.
                    if typeSize.isAccessibilitySize { buttons }
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            if !typeSize.isAccessibilitySize { buttons }
        }
        .padding(.bottom, 4)
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            if let latest = model.moments.last {
                Button("Open \(model.shortTitle(at: latest.place))") { open(latest.place) }
                    .buttonStyle(MainButton())
                    .accessibilityIdentifier("open-latest")
            }
            StopOrContinue(model: model, main: model.moments.isEmpty)
            if case .stopped = model.state, model.done > 0 {
                Button("See what's done", action: browse)
                    .buttonStyle(QuietButton())
                    .accessibilityIdentifier("see-done")
            }
        }
    }
}

/// The same, in one line under a screen you opened before the review was finished.
struct ReviewStatus: View {
    let model: ReviewModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Text(verbatim: model.slowNote ?? model.progress)
                .font(.footnote)
                .foregroundStyle(Theme.secondary(scheme))
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("review-progress")
            StopOrContinue(model: model).fixedSize()
        }
        .padding(.bottom, 4)
    }
}

extension ReviewModel {
    /// `10.Nxb5`.
    func shortTitle(at place: Int) -> String {
        guard place > 0, place <= notation.count else { return "" }
        return ReviewWording.number(before: line.positions[place - 1]) + notation[place - 1]
    }
}
