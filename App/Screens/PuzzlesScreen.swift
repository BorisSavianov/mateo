import BoardUI
import ChessCore
import SwiftUI

/// The next puzzle on the board, one press from starting, then today's, your own and the missed ones.
struct PuzzlesScreen: View {
    let app: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let puzzles = app.puzzles {
                PuzzlesHome(puzzles: puzzles)
            } else if case .failed(let problem) = app.library {
                ScrollView { VStack(alignment: .leading) { SectionTitle("Puzzles"); ProblemNote(app: app, problem: problem) } }
                    .padding(.horizontal, 16)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Theme.text(scheme))
    }
}

/// The large title of a section.
struct SectionTitle: View {
    let name: LocalizedStringKey
    @Environment(\.legibilityWeight) private var weight

    init(_ name: LocalizedStringKey) { self.name = name }

    var body: some View {
        Text(name).font(.custom(Lettering.face(weight), size: 32, relativeTo: .largeTitle)).accessibilityAddTraits(.isHeader)
            .frame(minHeight: 44)
    }
}

private struct PuzzlesHome: View {
    @Bindable var puzzles: PuzzlesModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 32) {
                    if showsBoard { picture }
                    ScrollView { VStack(alignment: .leading, spacing: 12) { SectionTitle("Puzzles"); list } }.scrollBounceBehavior(.basedOnSize)
                        .frame(minWidth: 280, maxWidth: 420)
                }
                .padding(.trailing, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: showsBoard ? .center : .leading)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) { SectionTitle("Puzzles"); if showsBoard { picture }; list }.padding(.horizontal, 16)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .task { await puzzles.refresh() }
        .sheet(isPresented: $puzzles.asksStart) { StartRating(puzzles: puzzles) }
    }

    private var showsBoard: Bool { puzzles.shown != nil }

    private var picture: some View {
        BoardView(controller: puzzles.board, style: .framed, use: .picture).accessibilityHidden(true)
    }

    @ViewBuilder private var list: some View {
        if let overview = puzzles.overview {
            VStack(alignment: .leading, spacing: 0) {
                if !overview.next.isEmpty { next(overview) }
                if overview.daily != nil {
                    PlaceRow(title: "Today’s puzzle", symbol: "calendar", detail: overview.dailySolved.map { $0 ? String(localized: "solved") : String(localized: "missed") }) { puzzles.start(.daily) }
                        .disabled(overview.dailySolved != nil)
                        .accessibilityIdentifier("daily")
                    Divider()
                }
                PlaceRow(title: "From your games", symbol: "chart.xyaxis.line", detail: overview.own.isEmpty ? nil : String(localized: "\(overview.own.count) waiting")) { puzzles.start(.own) }
                    .disabled(overview.own.isEmpty)
                    .accessibilityIdentifier("own")
                if overview.own.isEmpty {
                    Text("Nothing waiting. Wins you miss will show up here after a review.").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
                        .padding(.leading, 44).padding(.bottom, 12)
                }
                Divider()
                PlaceRow(title: "Missed before", symbol: "arrow.clockwise", detail: overview.missed.isEmpty ? String(localized: "none due") : String(localized: "\(overview.missed.count) to retry")) { puzzles.start(.missed) }
                    .disabled(overview.missed.isEmpty)
                    .accessibilityIdentifier("missed")
            }
        } else if puzzles.failed {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your puzzles couldn't be read.")
                Button("Try again") { Task { await puzzles.refresh() } }.buttonStyle(QuietButton())
            }
        } else {
            ProgressView().frame(maxWidth: .infinity, minHeight: 54)
        }
    }

    private func next(_ overview: PuzzlesModel.Overview) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                if let side = puzzles.shown {
                    Text(PuzzleWording.toMove(side)).font(.custom(Lettering.face(weight), size: 23, relativeTo: .title3))
                }
                Text(overview.needsStart ? "Ten puzzles" : "Ten puzzles, about \(PuzzleWording.level(of: overview.next))").font(.subheadline).foregroundStyle(Theme.secondary(scheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Start") { puzzles.start(.ten) }.buttonStyle(MainButton(wide: false)).accessibilityIdentifier("start-puzzles")
        }
        .padding(.vertical, 8)
    }
}

enum PuzzleWording {
    static func toMove(_ side: Side) -> LocalizedStringKey { side == .white ? "White to move" : "Black to move" }

    /// How hard they are, to the nearest 50.
    static func level(of cards: [PuzzleCard]) -> String {
        let ratings = cards.compactMap(\.rating)
        guard !ratings.isEmpty else { return "" }
        return "\(Int((Double(ratings.reduce(0, +)) / Double(ratings.count) / 50).rounded()) * 50)"
    }

    static func change(_ change: RatingChange) -> String {
        let step = change.after - change.before
        return step > 0 ? String(localized: "Puzzle rating, up \(step)") : step < 0 ? String(localized: "Puzzle rating, down \(-step)") : String(localized: "Puzzle rating, unchanged")
    }
}

/// Asked once, before your very first puzzle.
private struct StartRating: View {
    let puzzles: PuzzlesModel
    @State private var place = 12 // 1000
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dismiss) private var dismiss

    private static let lowest = 400, step = 50, count = 32
    private var rating: Int { Self.lowest + place * Self.step }

    var body: some View {
        ScrollView { content }
            .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Theme.text(scheme))
        .background(PageBackground())
        #if os(iOS)
        .presentationDetents([.fraction(0.68), .large])
        #else
        .frame(width: 440, height: 400)
        #endif
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Where should your puzzles start?").font(.custom(Lettering.face(weight), size: 23, relativeTo: .title2)).accessibilityAddTraits(.isHeader)
            Text("Your chess rating is a good guess. After a few puzzles the level adapts to you.").foregroundStyle(Theme.secondary(scheme))
            Text(verbatim: "\(rating)").font(.custom(Lettering.face(weight), size: 44, relativeTo: .largeTitle)).frame(maxWidth: .infinity).accessibilityHidden(true)
            Ruler(count: Self.count, place: place, tallEvery: 4) { place = $0 }
                .accessibilityElement()
                .accessibilityLabel(Text("Starting rating"))
                .accessibilityValue(Text(verbatim: "\(rating)"))
                .accessibilityAdjustableAction { place = min(max(place + ($0 == .increment ? 1 : -1), 0), Self.count) }
                .accessibilityIdentifier("start-rating")
            Button("Start with \(String(rating))") { Task { await puzzles.chooseStart(rating) } }.buttonStyle(MainButton()).accessibilityIdentifier("choose-start")
            Button("Not now") { dismiss() }.buttonStyle(QuietButton())
        }
        .padding(24)
    }
}
