import BoardUI
import ChessCore
import Review
import SwiftUI

/// Puzzles one after the other: the board, how the session is going, and what to do next.
struct PuzzleScreen: View {
    let puzzles: PuzzlesModel
    let session: PuzzleSession
    @Environment(\.boardHaptics) private var haptics
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.xl) {
                    board
                    VStack(spacing: Space.m) {
                        header
                        if typeSize.isAccessibilitySize { ScrollView { words } } else { ViewThatFits(in: .vertical) { words; ScrollView { words } } }
                        Spacer(minLength: 0)
                        buttons
                    }
                    .frame(minWidth: 240, maxWidth: 420)
                }
                .padding(.vertical, Space.s)
                .padding(.trailing, Space.margin)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    header.padding(.horizontal, Space.m)
                    ScrollViewReader { page in
                        ScrollView {
                            // Closer with very large words, which need the room.
                            VStack(spacing: typeSize.isAccessibilitySize ? Space.s : Space.l) {
                                board
                                words.padding(.horizontal, Space.margin)
                                // Two large buttons held at the bottom would cover the words, so the second follows them.
                                if typeSize.isAccessibilitySize { otherButton.padding(.horizontal, Space.margin) }
                            }
                            // On a wide screen the board leaves room for the words.
                            .frame(maxWidth: max(proxy.size.height * 0.62, 320))
                            .frame(maxWidth: .infinity)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .ruledWhileMore()
                        // With very large words how it went is brought into view above the button.
                        .onChange(of: session.stage) { _, stage in
                            if typeSize.isAccessibilitySize, stage == .solved || stage == .shown { page.scrollTo("said", anchor: .top) }
                        }
                    }
                    Group {
                        if typeSize.isAccessibilitySize { mainButton } else { buttons }
                    }
                    .padding(.horizontal, Space.margin)
                    .padding(.top, Space.s)
                }
                .padding(.bottom, Space.s)
            }
        }
        .foregroundStyle(.ink)
        .sensoryFeedback(trigger: session.stage) { _, stage in
            guard haptics else { return nil }
            return switch stage {
            case .solved: .success
            case .wrong: .impact(weight: .light)
            case .waiting, .yourMove, .shown, .finished: nil
            }
        }
        .onChange(of: session.stage) { _, stage in
            // What the words below the board say, for those who don't see them change.
            if stage != .waiting { AccessibilityNotification.Announcement(String(localized: title)).post() }
        }
    }

    private var board: some View {
        // The tick of a best move, once you've found the last one, and the pin of a wrong one once it's judged.
        var pin = session.stage == .solved ? puzzles.board.lastMove.map { (square: $0.to, label: MoveLabel.best) } : nil
        if let tried = session.verdict, !tried.counts, let label = tried.name.label { pin = (tried.move.to, label) }
        #if os(macOS)
        return PinnedBoard(controller: puzzles.board, pin: pin, framed: true, use: .full)
        #else
        return PinnedBoard(controller: puzzles.board, pin: pin, use: .full)
        #endif
    }

    // MARK: The top

    private var header: some View {
        HStack(spacing: Space.s) {
            Button { Task { await puzzles.leave() } } label: {
                #if os(macOS)
                HStack(spacing: Space.xs) { Image(systemName: "chevron.left"); Text("Puzzles") }.voice(.action).frame(minHeight: Target.least).contentShape(.rect)
                #else
                Image(systemName: "xmark").font(.title3.weight(.heavy)).frame(width: Target.least, height: Target.least).contentShape(.rect)
                #endif
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text("Close"))
            .accessibilityIdentifier("close")
            Progressed(results: session.results, index: session.index).frame(maxWidth: .infinity)
            Menu {
                Button("Turn board") { puzzles.board.turn() }
                Button("Copy position") { Pasteboard.copy(puzzles.board.game.position.fen) }
            } label: {
                Image(systemName: "ellipsis").font(.title3.weight(.heavy)).frame(width: Target.least, height: Target.least).contentShape(.rect)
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

    /// The chess mark for how this puzzle went.
    private var mark: String? {
        switch session.stage {
        case .wrong: "?"
        case .solved: "!"
        case .waiting, .yourMove, .shown, .finished: nil
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                if let mark { Stamp(mark: mark, voice: .headline).id("\(session.index) \(mark)") }
                Text(title).voice(.headline).minimumScaleFactor(0.5).foregroundStyle(session.stage == .yourMove ? .hot : .ink)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("puzzle-title")
            }
            .id("said")
            switch session.stage {
            case .waiting, .yourMove:
                if let words = session.hintWords {
                    Text(verbatim: words).voice(.name).accessibilityIdentifier("hint-words")
                } else {
                    Text("Find the best move.").foregroundStyle(.soft)
                }
            case .wrong: wrongWords
            case .solved, .shown:
                if let patterns = PatternNames.list(session.card?.patterns ?? []) { Text(verbatim: patterns).voice(.name) }
                Text(verbatim: session.solution.joined(separator: " ")).foregroundStyle(.soft).accessibilityIdentifier("solution")
                if let change = session.change { RatingLine(change: change) }
                if session.card?.isPractice == true { Text("Practice puzzles don't change your rating.").font(.subheadline).foregroundStyle(.soft) }
                if session.card?.kind == .own { Text("Puzzles from your own games don't change your rating.").font(.subheadline).foregroundStyle(.soft) }
                if session.card?.kind == .again { Text("Puzzles you missed before don't change your rating.").font(.subheadline).foregroundStyle(.soft) }
            case .finished:
                if let whole = session.whole { RatingLine(change: whole) }
                if session.solvedCount < session.cards.count && session.cards.first?.isPractice != true {
                    Text("Those you missed come back in three days.").foregroundStyle(.soft)
                }
            }
            if puzzles.failed { Text("This couldn't be saved.").foregroundStyle(.hot) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var wrongWords: some View {
        if let tried = session.verdict, let before = session.verdictBefore {
            if tried.counts {
                Text("\(before.san(for: tried.move)) is also strong, but not the move this puzzle is after.").accessibilityIdentifier("puzzle-verdict")
            } else {
                Text(verbatim: CoachWording.title(tried, before: before)).voice(.name).accessibilityIdentifier("puzzle-verdict")
                if let reason = tried.reason { ExplanationText(explanation: Explanation(reason), answered: false) }
            }
        } else {
            Text("Try again, or look at the solution.").foregroundStyle(.soft)
        }
    }

    private var buttons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            mainButton
            otherButton
        }
    }

    @ViewBuilder private var mainButton: some View {
        switch session.stage {
        case .waiting, .yourMove:
            solutionButton
        case .wrong:
            Button { session.takeBack() } label: { Text("Take back").lineLimit(1).minimumScaleFactor(0.5) }
                .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("take-back-try")
        case .solved, .shown:
            Button(session.index + 1 < session.cards.count ? "Next puzzle" : "Finish") { session.next() }
                .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("next-puzzle")
        case .finished:
            Button("Done") { Task { await puzzles.leave() } }.buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("done")
        }
    }

    private var solutionButton: some View {
        Button { session.showSolution() } label: {
            // One line, so that the button leaves the words above it their room.
            Text("Show the solution").lineLimit(1).minimumScaleFactor(0.5)
        }
        .buttonStyle(QuietButton()).accessibilityIdentifier("show-solution")
    }

    @ViewBuilder private var otherButton: some View {
        switch session.stage {
        case .waiting, .yourMove:
            if let title = HintLadder.button(after: session.hints?.rung ?? 0) {
                Button { session.showHint() } label: { Text(title).lineLimit(1).minimumScaleFactor(0.5) }
                    .buttonStyle(QuietButton()).disabled(!session.canHint).accessibilityIdentifier("hint")
            }
        case .wrong:
            solutionButton
        case .solved, .shown:
            Button("Look again") { session.lookAgain() }.buttonStyle(QuietButton()).accessibilityIdentifier("look-again")
        case .finished:
            if session.cards.first?.kind == .session && session.cards.first?.isPractice != true {
                Button("Ten more") { Task { await puzzles.leave(); puzzles.start(.ten) } }.buttonStyle(QuietButton()).accessibilityIdentifier("ten-more")
            }
        }
    }
}

/// A square for each puzzle, as in the margin of a score sheet: filled for a solved one, crossed for a
/// missed one, small for those to come, and the bar under the one you are on.
private struct Progressed: View {
    let results: [Bool?]
    let index: Int

    var body: some View {
        HStack(spacing: Space.xs) {
            ForEach(results.indices, id: \.self) { place in
                ZStack {
                    switch results[place] {
                    case true?: Rectangle().fill(.ink)
                    case false?: Cross().stroke(.ink, lineWidth: Stroke.block)
                    case nil: Rectangle().fill(.ink).padding(Space.xs + Stroke.hair)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 16, maxHeight: 16)
                .padding(.bottom, Space.s)
                .overlay(alignment: .bottom) { if place == index { Rectangle().fill(.hot).frame(height: Stroke.block) } }
            }
        }
        .frame(minHeight: Target.least) // the squares are one element to VoiceOver, and need its full size
        .contentShape(.rect)
        .accessibilityElement()
        .accessibilityLabel(Text(index < results.count ? "Puzzle \(index + 1) of \(results.count), \(results.count { $0 == true }) solved" : "\(results.count { $0 == true }) of \(results.count) solved"))
        .accessibilityIdentifier("puzzle-progress")
    }
}

private struct Cross: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

/// The rating and how far the needle has moved.
private struct RatingLine: View {
    let change: RatingChange
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(verbatim: "\(change.after)").voice(.name)
                Text(verbatim: PuzzleWording.change(change)).font(.subheadline).foregroundStyle(.soft)
            }
            Canvas { context, size in
                // Ten points to a mark, and the middle halfway between before and after.
                let step: CGFloat = 9, middle = Double(change.before + change.after) / 2, height = size.height / 2
                func x(_ rating: Double) -> CGFloat { size.width / 2 + CGFloat((rating - middle) / 10) * step }
                let reach = Int(size.width / 2 / step) + 1, first = Int(middle / 10) - reach
                let ink = GraphicsContext.Shading.color(Tone.ink.color(scheme, contrast))
                for mark in first...first + 2 * reach {
                    let length: CGFloat = mark.isMultiple(of: 5) ? 22 : 12
                    context.fill(Path(CGRect(x: x(Double(mark * 10)) - 1, y: height - length / 2, width: 2, height: length)), with: ink)
                }
                // A great change, as in the first puzzles, runs to the edge.
                func place(_ rating: Int) -> CGFloat { min(max(x(Double(rating)), 4), size.width - 4) }
                let from = place(change.before), to = place(change.after), hot = GraphicsContext.Shading.color(Tone.hot.color(scheme, contrast))
                context.fill(Path(CGRect(x: min(from, to), y: height + 14, width: abs(to - from), height: Stroke.block * 2)), with: hot)
                context.fill(Path(CGRect(x: to - 3, y: height - 20, width: 6, height: 40)), with: hot)
            }
            .frame(height: 44)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: PuzzleWording.change(change)))
        .accessibilityValue(Text(verbatim: "\(change.after)"))
        .accessibilityIdentifier("puzzle-rating")
    }
}
