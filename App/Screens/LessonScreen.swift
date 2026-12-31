import BoardUI
import ChessCore
import Lessons
import Review
import SwiftUI

/// A lesson over a review or a board. Closing it returns there.
struct LessonSheet: View {
    let app: AppModel
    let session: LessonSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        LessonScreen(session: session, back: "Close") { dismiss() }
            .background(PageBackground())
            .onChange(of: session.board.feedback) { _, new in if let new { app.hear(BoardSound.heard(for: new.kind)) } }
            // Take Back and Hint are the lesson's while it is up.
            .onAppear { app.sheetActions = .init(takeBack: { session.takeBack() }, hint: { session.showHint() }) }
            .onDisappear {
                app.sheetActions = nil
                session.leave()
            }
            #if os(macOS)
            .frame(width: 760, height: 560)
            .padding(Space.l)
            #else
            .padding(.top, Space.s)
            #endif
    }
}

/// One lesson: its board, what it asks, what your move was, and what to do next.
struct LessonScreen: View {
    let session: LessonSession
    /// Ten puzzles of the lesson's theme, where they can be started from here.
    var practise: ((String) -> Void)?
    /// Where closing leads, as the Mac's button says it.
    var back: LocalizedStringKey = "Learn"
    let close: () -> Void
    @Environment(\.boardHaptics) private var haptics
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height {
                HStack(spacing: Space.xl) {
                    board
                    VStack(spacing: Space.m) {
                        header
                        ScrollView { words }.scrollBounceBehavior(.basedOnSize).ruledWhileMore()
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
                    ScrollView {
                        VStack(spacing: typeSize.isAccessibilitySize ? Space.s : Space.l) {
                            board
                            words.padding(.horizontal, Space.margin)
                        }
                        // On a wide screen the board leaves room for the words.
                        .frame(maxWidth: max(proxy.size.height * 0.62, 320))
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .ruledWhileMore()
                    buttons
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
            case .wrong, .alsoGood, .thrown: .impact(weight: .light)
            case .yourMove, .checking, .finished, .failed: nil
            }
        }
        .onChange(of: session.stage) { _, _ in
            // What the words below the board say, for those who don't see them change.
            AccessibilityNotification.Announcement([title, said].compactMap(\.self).joined(separator: " ")).post()
        }
    }

    private var board: some View {
        // The tick of the answer, and the pin of another move once it's judged.
        var pin = session.stage == .solved ? session.board.lastMove.map { (square: $0.to, label: MoveLabel.best) } : nil
        if session.canTakeBack, let tried = session.tried, let label = tried.name.label { pin = (tried.move.to, label) }
        #if os(macOS)
        return PinnedBoard(controller: session.board, pin: pin, framed: true, use: .full)
        #else
        return PinnedBoard(controller: session.board, pin: pin, use: .full)
        #endif
    }

    private var header: some View {
        HStack(spacing: Space.s) {
            Button(action: close) {
                #if os(macOS)
                HStack(spacing: Space.xs) { Image(systemName: "chevron.left"); Text(back) }.voice(.action).frame(minHeight: Target.least).contentShape(.rect)
                #else
                Image(systemName: "xmark").font(.title3.weight(.heavy)).frame(width: Target.least, height: Target.least).contentShape(.rect)
                #endif
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text("Close"))
            .accessibilityIdentifier("close")
            Spacer(minLength: 0)
            if session.position != nil {
                Text("\(session.index + 1) of \(session.lesson.positions.count)").voice(.action).foregroundStyle(.soft)
                    .accessibilityIdentifier("lesson-progress")
            }
            Spacer(minLength: 0)
            Menu {
                Button("Turn board") { session.board.turn() }
                Button("Copy position") { Pasteboard.copy(session.board.game.position.fen) }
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

    private var title: String {
        switch session.stage {
        case .yourMove, .checking, .failed:
            session.side == .white ? String(localized: "White to move") : String(localized: "Black to move")
        case .thrown: String(localized: "That lets it slip")
        case .solved: String(localized: "That's it")
        case .alsoGood, .wrong: session.tried.map { CoachWording.title($0, before: session.start) } ?? ""
        case .finished: String(localized: "Lesson done")
        }
    }

    /// The sentence under the title.
    private var said: String? {
        switch session.stage {
        case .yourMove: session.hintWords ?? session.position?.prompt
        case .checking: String(localized: "Checking…")
        case .failed: String(localized: "That move couldn't be checked. Try again.")
        case .solved: why
        case .alsoGood: String(localized: "Also good, but this lesson is after something else.")
        case .thrown:
            session.goal == .queen ? String(localized: "This move gives up the win.") : String(localized: "This move gives up the draw.")
        case .wrong, .finished: nil
        }
    }

    private var why: String? {
        switch session.position?.task {
        case .find(_, let why): why
        case .playOut(.queen): String(localized: "The win is yours.")
        case .playOut(.hold): String(localized: "You held it.")
        case nil: nil
        }
    }

    /// What a played-out position asks for.
    private var aim: String? {
        switch session.goal {
        case .queen: String(localized: "Goal: queen the pawn.")
        case .hold(let moves): String(localized: "Goal: hold for \(moves) moves.")
        case nil: nil
        }
    }

    private var name: some View { Text(verbatim: session.lesson.title).font(.subheadline).foregroundStyle(.soft) }

    private var words: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            // With very large words what to do comes first, and the lesson's name after it.
            if !typeSize.isAccessibilitySize { name }
            Text(verbatim: title).voice(.headline).minimumScaleFactor(0.5).foregroundStyle(session.stage == .yourMove ? .hot : .ink)
                // On one line with very large words, or half of it is under the buttons. A tried move's name is longer.
                .lineLimit(typeSize.isAccessibilitySize && session.tried == nil ? 1 : nil)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("lesson-title")
            if let aim, session.stage != .finished { Text(verbatim: aim).foregroundStyle(.soft).accessibilityIdentifier("lesson-goal") }
            if let said { Text(verbatim: said).voice(.name).accessibilityIdentifier("lesson-said") }
            if case .wrong(let tried) = session.stage, let reason = tried.reason { ExplanationText(explanation: Explanation(reason), answered: false) }
            if typeSize.isAccessibilitySize { name }
            // The idea, before the first position and once more at the end.
            if session.index == 0 || session.stage == .finished {
                ForEach(session.lesson.idea, id: \.self) { Text(verbatim: $0) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The buttons

    private var buttons: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            switch session.stage {
            case .yourMove, .checking, .failed:
                hintButton
            case .alsoGood, .wrong, .thrown:
                Button { session.takeBack() } label: { Text("Take back").lineLimit(1).minimumScaleFactor(0.5) }
                    .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("take-back-try")
                hintButton
            case .solved:
                Button(session.index + 1 < session.lesson.positions.count ? "Next" : "Finish") { session.next() }
                    .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("next-position")
            case .finished:
                if let practise, let theme = session.lesson.practice {
                    Button { practise(theme) } label: { Text("Practice puzzles").lineLimit(1).minimumScaleFactor(0.5) }
                        .buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("practise")
                    Button("Done", action: close).buttonStyle(QuietButton()).accessibilityIdentifier("done")
                } else {
                    Button("Done", action: close).buttonStyle(MainButton()).keyboardShortcut(.defaultAction).accessibilityIdentifier("done")
                }
            }
        }
    }

    @ViewBuilder private var hintButton: some View {
        if session.answer != nil, let title = HintLadder.button(after: session.hints?.rung ?? 0) {
            Button { session.showHint() } label: { Text(title).lineLimit(1).minimumScaleFactor(0.5) }
                .buttonStyle(QuietButton()).disabled(!session.canHint).accessibilityIdentifier("hint")
        }
    }
}
