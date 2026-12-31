import BoardUI
import Review
import SwiftUI

/// What keeps happening: the mistakes that come back in your latest reviewed games, and the way to each of them.
struct HabitsSection: View {
    let app: AppModel
    @State private var list: HabitList?
    @State private var open: Habit?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if let list, !list.habits.groups.isEmpty {
                Text("What keeps happening").font(.subheadline).foregroundStyle(.soft).accessibilityAddTraits(.isHeader)
                ForEach(list.habits.groups, id: \.habit) { group in row(group, list) }
                if list.habits.unexplained > 0 {
                    Text(list.habits.unexplained == 1 ? "1 more slip has no reason the board can prove."
                         : "\(list.habits.unexplained) more slips have no reason the board can prove.")
                        .font(.subheadline).foregroundStyle(.soft)
                }
            } else if let list {
                NotYet(title: "What keeps happening",
                       text: list.habits.games == 0 ? "Review a few of your games, and the mistakes you repeat appear here."
                           : "No mistake has come up twice in your reviewed games.")
                    .accessibilityIdentifier("habits-empty")
            }
        }
        // Again after a review, and once the database is open.
        .task(id: [app.database == nil ? 0 : 1, app.reviewsClosed]) {
            guard let database = app.database else { return }
            list = try? await HabitList.read(database, names: app.names)
        }
    }

    @ViewBuilder private func row(_ group: Habits.Group, _ list: HabitList) -> some View {
        let isOpen = open == group.habit
        VStack(alignment: .leading, spacing: Space.s) {
            Button { open = isOpen ? nil : group.habit } label: {
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                        Text(verbatim: HabitWording.name(group.habit)).voice(.action).frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(group.moments.count) times").foregroundStyle(.soft)
                        Image(systemName: isOpen ? "chevron.up" : "chevron.down").foregroundStyle(.soft).accessibilityHidden(true)
                    }
                    Text(verbatim: HabitWording.advice(group.habit)).font(.subheadline).foregroundStyle(.soft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: Target.least)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? Text("Expanded") : Text("Collapsed"))
            .accessibilityIdentifier("habit")
            if isOpen {
                ForEach(group.moments, id: \.self) { moment in
                    if let listed = list.listed[moment] {
                        Button { app.openReview(of: moment.game, at: .moves, move: moment.halfMove) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: listed.title).foregroundStyle(.ink)
                                Text(verbatim: listed.detail).font(.subheadline).foregroundStyle(.soft)
                            }
                            .multilineTextAlignment(.leading)
                            .padding(.leading, Space.l)
                            .frame(maxWidth: .infinity, minHeight: Target.least, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("habit-moment")
                    }
                }
            }
            Rule(thickness: Stroke.hair)
        }
    }
}
