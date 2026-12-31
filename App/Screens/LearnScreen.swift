import BoardUI
import Lessons
import SwiftUI

/// The lessons, middlegame first, and how far you are in each.
struct LearnScreen: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle("Learn")
                if let lessons = app.lessons {
                    part("Middlegame", .middlegame, lessons)
                    part("Endgame", .endgame, lessons)
                    if lessons.failed { Text("This couldn't be saved.").foregroundStyle(.hot).padding(.top, Space.s) }
                } else if case .failed(let problem) = app.library {
                    ProblemNote(app: app, problem: problem)
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: Target.bar)
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(.horizontal, Space.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.ink)
        .task(id: app.lessons != nil) { await app.lessons?.refresh() }
    }

    @ViewBuilder private func part(_ name: LocalizedStringKey, _ part: Lesson.Part, _ lessons: LessonsModel) -> some View {
        let own = lessons.lessons.filter { $0.part == part }
        if !own.isEmpty {
            Text(name).voice(.name).accessibilityAddTraits(.isHeader).padding(.top, Space.l)
            ForEach(own) { lesson in
                PlaceRow(title: "\(lesson.title)", detail: detail(lesson, lessons.solved[lesson.id, default: 0])) { lessons.start(lesson) }
                    .accessibilityIdentifier("lesson-\(lesson.id)")
            }
        }
    }

    private func detail(_ lesson: Lesson, _ solved: Int) -> String? {
        if solved >= lesson.positions.count { return String(localized: "done") }
        return solved > 0 ? String(localized: "\(solved) of \(lesson.positions.count)") : nil
    }
}
