import BoardUI
import Charts
import SwiftUI
import Training

/// Your puzzle rating, the days you practised, the results by theme, and the quiet strength estimate.
struct ProgressScreen: View {
    let app: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                SectionTitle("Progress")
                if let progress = app.progress {
                    if let shown = progress.shown {
                        if shown.isEmpty { NothingYet(app: app) } else { figures(shown) }
                    } else if progress.failed {
                        Text("Your progress couldn’t be read.")
                        Button("Try again") { Task { await progress.refresh() } }.buttonStyle(QuietButton())
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                } else if case .failed(let problem) = app.library {
                    ProblemNote(app: app, problem: problem)
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.bottom, Space.xl)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(.ink)
        .task(id: app.database != nil) { await app.progress?.refresh() }
    }

    @ViewBuilder private func figures(_ shown: ProgressModel.Shown) -> some View {
        rating(shown.figures)
        Rule(thickness: Stroke.block)
        days(shown)
        Rule(thickness: Stroke.block)
        themes(shown.figures)
        Rule(thickness: Stroke.block)
        strength(shown.figures.strength)
    }

    // MARK: The rating

    @ViewBuilder private func rating(_ figures: ProgressFigures) -> some View {
        if let rating = figures.puzzleRating {
            VStack(alignment: .leading, spacing: Space.s) {
                // The number never wraps. Large words go under it.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.s))
                layout {
                    Text(verbatim: "\(rating)").voice(.shout)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .layoutPriority(1)
                    Text("Puzzle rating").voice(.action)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("puzzle-rating")
                if figures.curve.count > 1 { RatingCurve(points: figures.curve) }
            }
        } else {
            Hint(title: "Puzzle rating", text: "It appears after your first puzzle.")
        }
    }

    // MARK: The days

    private func days(_ shown: ProgressModel.Shown) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.l)) : AnyLayout(HStackLayout(spacing: Space.xl))
        return layout {
            Month(month: shown.month, today: shown.today)
            VStack(alignment: .leading, spacing: 0) {
                Text(shown.month.count == 1 ? "1 day" : "\(shown.month.count) days").voice(.name)
                Text("of practice in \(shown.month.first.date.formatted(.dateTime.month(.wide)))").foregroundStyle(.soft)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("practice-days")
        }
    }

    // MARK: Themes

    @ViewBuilder private func themes(_ figures: ProgressFigures) -> some View {
        let named = figures.themes.compactMap { theme in PatternNames.name(theme.name).map { (theme, $0) } }
        if named.isEmpty {
            Hint(title: "Puzzles solved by theme", text: "A theme, such as forks, appears once you’ve met it in five puzzles.")
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Puzzles solved by theme").font(.subheadline).foregroundStyle(.soft).accessibilityAddTraits(.isHeader)
                ForEach(named, id: \.0.name) { theme, name in ThemeLine(name: name, result: theme) }
            }
        }
    }

    // MARK: Strength

    @ViewBuilder private func strength(_ strength: StrengthEstimate) -> some View {
        if let range = strength.range {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs)) : AnyLayout(HStackLayout())
            layout {
                Text("Strength against the computer").frame(maxWidth: .infinity, alignment: .leading)
                Text("about \(String(range.lowerBound)) to \(String(range.upperBound))").foregroundStyle(.soft)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("strength")
        } else {
            Hint(title: "Strength against the computer",
                 text: strength.missingGames == 1 ? "An estimate appears after 1 more finished game without hints or takebacks."
                     : "An estimate appears after \(strength.missingGames) more finished games without hints or takebacks.")
                .accessibilityIdentifier("strength")
        }
    }
}

/// A figure that isn't there yet, and what brings it: a question the sheet hasn't answered.
private struct Hint: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(verbatim: "?").voice(.headline).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).voice(.action)
                Text(text).font(.subheadline).foregroundStyle(.soft)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct NothingYet: View {
    let app: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Hint(title: "Puzzle rating", text: "It appears after your first puzzle.")
            Hint(title: "Days of practice", text: "Every day with a puzzle is marked in the month.")
            Hint(title: "Puzzles solved by theme", text: "A theme, such as forks, appears once you’ve met it in five puzzles.")
            Hint(title: "Strength against the computer", text: "An estimate appears after ten finished games without hints or takebacks.")
            Button("Go to Puzzles") { app.section = .puzzles }.buttonStyle(MainButton()).accessibilityIdentifier("go-to-puzzles")
        }
    }
}

/// The rating from day to day. The system reads it out as an audio graph.
private struct RatingCurve: View {
    let points: [ProgressFigures.RatingPoint]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            chart
            // Large words on an axis run into each other, so the first and last date stand under the graph instead.
            if typeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.l) { date(points[0], "curve-from").fixedSize(); Spacer(minLength: 0); date(points[points.count - 1], "curve-to").fixedSize() }
                    VStack(alignment: .leading, spacing: Space.xs) { date(points[0], "curve-from"); date(points[points.count - 1], "curve-to") }
                }
            }
        }
    }

    private var format: Date.FormatStyle { long ? .dateTime.month(.wide) : .dateTime.day().month(.abbreviated) }

    private func date(_ point: ProgressFigures.RatingPoint, _ id: String) -> some View {
        Text(point.day.date, format: format).font(.caption).foregroundStyle(.soft).accessibilityIdentifier(id)
    }

    private var chart: some View {
        let ratings = points.map(\.rating), lowest = ratings.min()!, highest = ratings.max()!
        let floor = Double(lowest) - max(Double(highest - lowest) * 0.25, 20), top = Double(highest) + 10
        return Chart {
            ForEach(points, id: \.day) { point in
                AreaMark(x: .value("Day", point.day.date), yStart: .value("Lowest", floor), yEnd: .value("Puzzle rating", Double(point.rating)))
                    .foregroundStyle(.ink.opacity(0.14))
                    .accessibilityHidden(true)
                LineMark(x: .value("Day", point.day.date), y: .value("Puzzle rating", Double(point.rating)))
                    .foregroundStyle(Tone.ink)
                    .lineStyle(StrokeStyle(lineWidth: Stroke.block, lineJoin: .miter))
            }
            if let last = points.last {
                PointMark(x: .value("Day", last.day.date), y: .value("Puzzle rating", Double(last.rating)))
                    .foregroundStyle(Tone.hot).symbol(.square).symbolSize(100).accessibilityHidden(true)
            }
        }
        .chartYScale(domain: floor...top)
        .chartYAxis(.hidden)
        .chartXAxis(typeSize.isAccessibilitySize ? .hidden : .automatic)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: format).foregroundStyle(Tone.soft).font(.caption)
            }
        }
        .frame(height: 150)
        .accessibilityLabel(Text("Puzzle rating over time"))
        .accessibilityIdentifier("rating-curve")
    }

    /// Whole months for names, days for anything shorter.
    private var long: Bool { points.last!.day.days(since: points[0].day) > 62 }
}

/// The month as a calendar of squares. A day of practice is filled, and today has a hot frame.
private struct Month: View {
    let month: PracticeMonth
    let today: LocalDay
    @Environment(\.calendar) private var calendar

    var body: some View {
        let blank = (month.firstWeekday - calendar.firstWeekday + 7) % 7, cells = blank + month.practised.count
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<(cells + 6) / 7, id: \.self) { week in
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        let day = week * 7 + column - blank
                        if month.practised.indices.contains(day) {
                            let isToday = month.first.adding(day) == today
                            Rectangle()
                                .fill(month.practised[day] ? Tone.ink : .wash)
                                .overlay { if isToday { Rectangle().strokeBorder(.hot, lineWidth: Stroke.block) } }
                                .frame(width: 24, height: 24)
                        } else {
                            Color.clear.frame(width: 24, height: 24)
                        }
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Days you practised"))
        .accessibilityValue(Text(verbatim: practised))
    }

    private var practised: String {
        let days = month.practised.indices.filter { month.practised[$0] }.map { "\($0 + 1)" }
        return days.isEmpty ? String(localized: "none") : days.formatted(.list(type: .and))
    }
}

private struct ThemeLine: View {
    let name: String
    let result: ThemeResult
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize > .xLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        layout {
            Text(verbatim: name).voice(.action).frame(width: typeSize > .xLarge ? nil : 150, alignment: .leading)
            GeometryReader { proxy in
                Rectangle().fill(.wash)
                Rectangle().fill(.ink).frame(width: max(proxy.size.width * CGFloat(result.percent) / 100, 8)).opacity(result.percent > 0 ? 1 : 0)
            }
            .frame(height: Stroke.turn)
            Text(verbatim: "\(result.percent)%").foregroundStyle(.soft).frame(minWidth: 48, alignment: .trailing)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text("\(result.solved) of \(result.tried) solved"))
    }
}

extension LocalDay {
    /// Noon, so that no change of the clocks can move it into another day.
    var date: Date {
        let parts = description.split(separator: "-").compactMap { Int($0) }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? .distantPast
    }
}
