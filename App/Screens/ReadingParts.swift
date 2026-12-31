import BoardUI
import Lessons
import Review
import SwiftUI

/// The button that asks what a position is about, and takes you back to the move.
struct PlanButton: View {
    let isOpen: Bool
    var closing: LocalizedStringKey = "Back to the move"
    let act: () -> Void

    var body: some View {
        Button(action: act) {
            Text(isOpen ? closing : "What's the plan?").lineLimit(1).minimumScaleFactor(0.5)
        }
        .buttonStyle(QuietButton())
        .accessibilityIdentifier("plan")
    }
}

/// What there is to read: that it's being looked for, or what it says.
struct PlanText: View {
    let model: ReadingModel
    var full = true
    var openLesson: ((Lesson) -> Void)?

    var body: some View {
        if model.state == .searching { Text("Reading the position…").foregroundStyle(.soft) }
        if let shown = model.shown {
            ReadingView(reading: shown, full: full, engineFailed: model.state == .engineFailed(shown))
            // Only where the reading may say what kind of move is right.
            if full, let openLesson, let lesson = Course.lessons.first(where: { $0.id == LessonLink.id(for: shown) }) {
                Button { openLesson(lesson) } label: { Text("Lesson: \(lesson.title)").multilineTextAlignment(.center) }
                    .buttonStyle(QuietButton())
                    .accessibilityIdentifier("lesson-link")
            }
        }
    }
}

/// What a reading says: the facts with their numbers and, where nothing is given away by it, the plan.
struct ReadingView: View {
    let reading: Reading
    /// Before a key moment is answered only the board speaks: piece or pawn would give the move away.
    let full: Bool
    var engineFailed = false

    var body: some View {
        let text = reading.text
        VStack(alignment: .leading, spacing: Space.s) {
            if (full || reading.state != .read) && !text.summary.isEmpty { Text(verbatim: text.summary) }
            if !full && reading.state == .read && text.points.isEmpty { Text("Nothing on the board stands out.") }
            NumberedPoints(points: text.points)
            if full && !reading.line.isEmpty {
                Text("Best line: \(ReviewWording.line(reading.line, from: reading.position))")
                // What the sentences that follow mean by "it".
                ForEach(Array(text.deeds.enumerated()), id: \.offset) { Text(verbatim: $0.element) }
            }
            if engineFailed { Text("The engine couldn't start.").foregroundStyle(.soft) }
        }
        .foregroundStyle(.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reading")
    }
}
