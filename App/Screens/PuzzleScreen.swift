import BoardUI
import ChessCore
import SwiftUI

/// Puzzles one after the other: the board, how the session is going, and what to do next.
struct PuzzleScreen: View {
    let puzzles: PuzzlesModel
    let session: PuzzleSession
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: 24) {
                    board
                    VStack(spacing: 12) {
                        header
                        if typeSize.isAccessibilitySize { ScrollView { words } } else { ViewThatFits(in: .vertical) { words; ScrollView { words } } }
                        Spacer(minLength: 0)
                        buttons
                    }
                    .frame(minWidth: 240, maxWidth: 420)
                }
                .padding(.vertical, 8)
                .padding(.trailing, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    header.padding(.horizontal, 12)
                    ScrollView {
                        VStack(spacing: 16) {
                            board
                            words.padding(.horizontal, 16)
                        }
                        // On a wide screen the board leaves room for the words.
                        .frame(maxWidth: max(proxy.size.height * 0.62, 320))
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    buttons.padding(.horizontal, 16).padding(.top, 8)
                }
                .padding(.bottom, 8)
            }
        }
        .foregroundStyle(Theme.text(scheme))
        .onChange(of: session.stage) { _, stage in
            // What the words below the board say, for those who don't see them change.
            if stage != .waiting { AccessibilityNotification.Announcement(String(localized: title)).post() }
        }
    }

    private var board: some View {
        #if os(macOS)
        BoardView(controller: puzzles.board, style: .framed)
        #else
        BoardView(controller: puzzles.board)
        #endif
    }

    // MARK: The top

    private var header: some View {
        HStack(spacing: 8) {
            Button { Task { await puzzles.leave() } } label: {
                #if os(macOS)
                HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("Puzzles") }.frame(minHeight: 44).contentShape(.rect)
                #else
                Image(systemName: "xmark").font(.title3).frame(width: 44, height: 44).contentShape(.rect)
                #endif
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text("Close"))
            .accessibilityIdentifier("close")
            Progressed(results: session.results, index: session.index).frame(maxWidth: .infinity)
            Menu {
                Button("Turn board") { puzzles.board.turn() }
                Button("Copy position") { Clipboard.copy(puzzles.board.game.position.fen) }
            } label: {
                Image(systemName: "ellipsis").font(.title3).frame(width: 44, height: 44).contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel(Text("More"))
            .accessibilityIdentifier("more")
        }
    }

    // MARK: The words

    private var title: LocalizedStringResource {
        switch session.stage {
        case .waiting, .yourMove: session.you == .white ? "White to move" : "Black to move"
        case .wrong: "Not that one"
        case .solved: session.results[session.index] == true ? "Solved" : "That's it"
        case .shown: "The solution"
        case .finished: "\(session.solvedCount) of \(session.cards.count) solved"
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.custom(Lettering.face(weight), size: 30, relativeTo: .title)).accessibilityAddTraits(.isHeader).accessibilityIdentifier("puzzle-title")
            switch session.stage {
            case .waiting, .yourMove: Text("Find the best move.").foregroundStyle(Theme.secondary(scheme))
            case .wrong: Text("Try again, or look at the solution.").foregroundStyle(Theme.secondary(scheme))
            case .solved, .shown:
                if let patterns = PatternNames.list(session.card?.patterns ?? []) { Text(verbatim: patterns) }
                Text(verbatim: session.solution.joined(separator: " ")).foregroundStyle(Theme.secondary(scheme)).accessibilityIdentifier("solution")
                if let change = session.change { RatingLine(change: change) }
                if session.card?.kind == .own { Text("Puzzles from your own games don't change your rating.").font(.subheadline).foregroundStyle(Theme.secondary(scheme)) }
                if session.card?.kind == .again { Text("Puzzles you missed before don't change your rating.").font(.subheadline).foregroundStyle(Theme.secondary(scheme)) }
            case .finished:
                if let whole = session.whole { RatingLine(change: whole) }
                if session.solvedCount < session.cards.count { Text("Those you missed come back in three days.").foregroundStyle(Theme.secondary(scheme)) }
            }
            if puzzles.failed { Text("This couldn't be saved.").foregroundStyle(Theme.accent(scheme)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var buttons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            switch session.stage {
            case .waiting, .yourMove, .wrong:
                Button("Show the solution") { session.showSolution() }.buttonStyle(QuietButton()).accessibilityIdentifier("show-solution")
            case .solved, .shown:
                Button(session.index + 1 < session.cards.count ? "Next puzzle" : "Finish") { session.next() }
                    .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("next-puzzle")
                Button("Look again") { session.lookAgain() }.buttonStyle(QuietButton()).accessibilityIdentifier("look-again")
            case .finished:
                Button("Done") { Task { await puzzles.leave() } }.buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("done")
                if session.cards.first?.kind == .session {
                    Button("Ten more") { Task { await puzzles.leave(); puzzles.start(.ten) } }.buttonStyle(QuietButton()).accessibilityIdentifier("ten-more")
                }
            }
        }
    }
}

/// A diamond for each puzzle: green for a solved one, an outline for a missed one, small for those to come.
private struct Progressed: View {
    let results: [Bool?]
    let index: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(results.indices, id: \.self) { place in
                let result = results[place]
                ZStack {
                    switch result {
                    case true?: Diamond().fill(Theme.solved(scheme))
                    case false?: Diamond().stroke(Theme.mark(scheme, strong: true), lineWidth: 2).padding(1)
                    case nil: Diamond().fill(Theme.mark(scheme, strong: false).opacity(0.7)).padding(5)
                    }
                }
                .frame(maxWidth: 18)
                .frame(height: 18)
                .padding(.bottom, 8)
                .overlay(alignment: .bottom) { if place == index { Capsule().fill(Theme.brassLine(scheme)).frame(height: 3) } }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(index < results.count ? "Puzzle \(index + 1) of \(results.count), \(results.count { $0 == true }) solved" : "\(results.count { $0 == true }) of \(results.count) solved"))
        .accessibilityIdentifier("puzzle-progress")
    }
}

private struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        let half = min(rect.width, rect.height) / 2, x = rect.midX, y = rect.midY
        return Path { path in
            path.addLines([CGPoint(x: x, y: y - half), CGPoint(x: x + half, y: y), CGPoint(x: x, y: y + half), CGPoint(x: x - half, y: y)])
            path.closeSubpath()
        }
    }
}

/// The rating and how far the needle has moved.
private struct RatingLine: View {
    let change: RatingChange
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(change.after)").font(.custom(Lettering.face(weight), size: 25, relativeTo: .title2))
                Text(verbatim: PuzzleWording.change(change)).font(.subheadline).foregroundStyle(Theme.secondary(scheme))
            }
            Canvas { context, size in
                // Ten points to a mark, and the middle halfway between before and after.
                let spacing: CGFloat = 9, middle = Double(change.before + change.after) / 2, height = size.height / 2 + 4
                func x(_ rating: Double) -> CGFloat { size.width / 2 + CGFloat((rating - middle) / 10) * spacing }
                let reach = Int(size.width / 2 / spacing) + 1, first = Int(middle / 10) - reach
                for mark in first...first + 2 * reach {
                    let tall = mark.isMultiple(of: 5), length: CGFloat = tall ? 22 : 13
                    context.fill(Path(roundedRect: CGRect(x: x(Double(mark * 10)) - 1, y: height - length / 2, width: 2, height: length), cornerRadius: 1),
                                 with: .color(Theme.mark(scheme, strong: tall)))
                }
                // A great change, as in the first puzzles, runs to the edge.
                func place(_ rating: Int) -> CGFloat { min(max(x(Double(rating)), 6), size.width - 6) }
                let from = place(change.before), to = place(change.after), brass = GraphicsContext.Shading.color(Theme.brassLine(scheme))
                context.fill(Path(CGRect(x: min(from, to), y: height - 2, width: abs(to - from), height: 4)), with: brass)
                context.fill(Path(roundedRect: CGRect(x: from - 1, y: height - 14, width: 2, height: 28), cornerRadius: 1), with: brass)
                context.fill(Path(roundedRect: CGRect(x: to - 1.5, y: height - 17, width: 3, height: 34), cornerRadius: 1.5), with: brass)
                context.fill(Path { path in
                    path.addLines([CGPoint(x: to, y: height - 24), CGPoint(x: to + 5, y: height - 19), CGPoint(x: to, y: height - 14), CGPoint(x: to - 5, y: height - 19)])
                }, with: brass)
            }
            .frame(height: 52)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: PuzzleWording.change(change)))
        .accessibilityValue(Text(verbatim: "\(change.after)"))
        .accessibilityIdentifier("puzzle-rating")
    }
}

enum Clipboard {
    static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
