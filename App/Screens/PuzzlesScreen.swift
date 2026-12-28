import BoardUI
import ChessCore
import SwiftUI

/// The next puzzle on the board, one press from starting, then today's, your own and the missed ones.
struct PuzzlesScreen: View {
    let app: AppModel

    var body: some View {
        Group {
            if let puzzles = app.puzzles {
                PuzzlesHome(puzzles: puzzles)
            } else if case .failed(let problem) = app.library {
                ScrollView { VStack(alignment: .leading) { SectionTitle("Puzzles"); ProblemNote(app: app, problem: problem) } }
                    .padding(.horizontal, Space.margin)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.ink)
    }
}

/// The large title of a section.
struct SectionTitle: View {
    let name: LocalizedStringKey

    init(_ name: LocalizedStringKey) { self.name = name }

    var body: some View {
        Text(name).voice(.title).accessibilityAddTraits(.isHeader)
            .frame(minHeight: Target.least)
    }
}

private struct PuzzlesHome: View {
    @Bindable var puzzles: PuzzlesModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var boardHeight: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.xxl) {
                    if showsBoard { picture.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { boardHeight = $0 }
                        .padding(.leading, Space.margin).layoutPriority(1) }
                    ScrollView { VStack(alignment: .leading, spacing: 0) { SectionTitle("Puzzles"); standing; list } }.scrollBounceBehavior(.basedOnSize)
                        .frame(minWidth: 280, maxWidth: 420)
                        .frame(height: showsBoard ? boardHeight.map { max($0, Short.moves) } : nil)
                }
                .padding(.trailing, Space.margin)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: showsBoard ? .center : .leading)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionTitle("Puzzles").padding(.horizontal, Space.margin)
                        standing.padding(.horizontal, Space.margin)
                        // Small enough that the button and the other puzzles fit under it.
                        if showsBoard, !(typeSize.isAccessibilitySize && proxy.size.height < Short.smallest) { picture(proxy.size) }
                        list.padding(.horizontal, Space.margin)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .task { await puzzles.refresh() }
        .sheet(isPresented: $puzzles.asksStart) { StartRating(puzzles: puzzles) }
    }

    private var showsBoard: Bool { puzzles.shown != nil }

    private func picture(_ space: CGSize) -> some View {
        let most = space.height * (typeSize.isAccessibilitySize ? 0.25 : 0.5)
        return picture.frame(maxWidth: .infinity).frame(maxHeight: min(space.width - 2 * Space.margin, most))
            .padding(.top, Space.s)
    }

    private var picture: some View {
        BoardView(controller: puzzles.board, style: .framed, use: .picture).accessibilityHidden(true)
    }

    /// Whose move it is in the next puzzle, said large above its board.
    @ViewBuilder private var standing: some View {
        if let overview = puzzles.overview, !overview.next.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if let side = puzzles.shown {
                    Text(PuzzleWording.toMove(side)).voice(.headline).lineLimit(typeSize.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.5)
                }
                Text(overview.needsStart ? "Ten puzzles" : "Ten puzzles, about \(PuzzleWording.level(of: overview.next))").font(.subheadline).foregroundStyle(.soft)
            }
            .padding(.vertical, Space.s)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var list: some View {
        if let overview = puzzles.overview {
            VStack(alignment: .leading, spacing: 0) {
                if !overview.next.isEmpty {
                    Button("Start") { puzzles.start(.ten) }.buttonStyle(MainButton()).accessibilityIdentifier("start-puzzles")
                        .padding(.vertical, Space.m)
                }
                if overview.daily != nil {
                    PlaceRow(title: "Today’s puzzle", detail: overview.dailySolved.map { $0 ? String(localized: "solved") : String(localized: "missed") }) { puzzles.start(.daily) }
                        .disabled(overview.dailySolved != nil)
                        .accessibilityIdentifier("daily")
                }
                PlaceRow(title: "From your games", detail: overview.own.isEmpty ? nil : String(localized: "\(overview.own.count) waiting")) { puzzles.start(.own) }
                    .disabled(overview.own.isEmpty)
                    .accessibilityIdentifier("own")
                if overview.own.isEmpty {
                    Text("Nothing waiting. Wins you miss will show up here after a review.").font(.subheadline).foregroundStyle(.soft)
                        .padding(.vertical, Space.s)
                }
                PlaceRow(title: "Missed before", detail: overview.missed.isEmpty ? String(localized: "none due") : String(localized: "\(overview.missed.count) to retry")) { puzzles.start(.missed) }
                    .disabled(overview.missed.isEmpty)
                    .accessibilityIdentifier("missed")
            }
        } else if puzzles.failed {
            VStack(alignment: .leading, spacing: Space.m) {
                Stamp(mark: "?!", voice: .headline)
                Text("Your puzzles couldn't be read.")
                Button("Try again") { Task { await puzzles.refresh() } }.buttonStyle(QuietButton())
            }
        } else {
            ProgressView().frame(maxWidth: .infinity, minHeight: Target.bar)
        }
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
    @Environment(\.dismiss) private var dismiss

    private static let lowest = 400, step = 50, count = 32
    private var rating: Int { Self.lowest + place * Self.step }

    var body: some View {
        ScrollView { content }
            .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(.ink)
        .background(PageBackground())
        #if os(iOS)
        .presentationDetents([.fraction(0.68), .large])
        #else
        .frame(width: 440, height: 400)
        #endif
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("Where should your puzzles start?").voice(.name).accessibilityAddTraits(.isHeader)
            Text("Your chess rating is a good guess. After a few puzzles the level adapts to you.").foregroundStyle(.soft)
            Text(verbatim: "\(rating)").voice(.headline).foregroundStyle(.hot).frame(maxWidth: .infinity).accessibilityHidden(true)
            Ruler(count: Self.count, place: place, tallEvery: 4) { place = $0 }
                .accessibilityElement()
                .accessibilityLabel(Text("Starting rating"))
                .accessibilityValue(Text(verbatim: "\(rating)"))
                .accessibilityAdjustableAction { place = min(max(place + ($0 == .increment ? 1 : -1), 0), Self.count) }
                .accessibilityIdentifier("start-rating")
            Button("Start with \(String(rating))") { Task { await puzzles.chooseStart(rating) } }.buttonStyle(MainButton()).accessibilityIdentifier("choose-start")
            Button("Not now") { dismiss() }.buttonStyle(QuietButton())
        }
        .padding(Space.xl)
    }
}
