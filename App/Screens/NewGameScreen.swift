import BoardUI
import ChessCore
import Engines
import GameSession
import SwiftUI

/// Strength, style, colour, time and opening on one screen. Everything has a fair default.
struct NewGameScreen: View {
    @Bindable var app: AppModel
    @State private var choosesOpening = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { app.cancelNewGame() } label: {
                    Image(systemName: "xmark").font(.title3).frame(minWidth: 44, minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text("Close"))
                Text("New game").font(.custom(Lettering.face(weight), size: 20, relativeTo: .title3))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                Color.clear.frame(width: 44, height: 1) // so that the title is in the middle
            }
            ScrollViewReader { page in
                ScrollView {
                    choices { withAnimation(reduceMotion ? nil : .smooth) { page.scrollTo("time", anchor: .center) } }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            Button("Start game") { app.startGame() }
                .buttonStyle(MainButton())
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("start-game")
                .padding(.vertical, 12)
        }
        .foregroundStyle(Theme.text(scheme))
        .sheet(isPresented: $choosesOpening) {
            if let openings = app.openings { OpeningScreen(list: openings, opening: $app.choice.opening) }
        }
        .task { await app.loadOpenings() }
        #if MATEO_TEST
        .task {
            guard TestHooks.wants(sheet: "opening") else { return }
            await app.loadOpenings()
            choosesOpening = true
        }
        #endif
    }

    private func choices(showTime: @escaping () -> Void) -> some View {
        VStack(spacing: 28) {
            if let start = app.newGameStart {
                Text(start.sideToMove == .white ? "From your position, with White to move" : "From your position, with Black to move")
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("from-position")
            }
            strength
            if app.choice.strength != .stockfish { StyleChoice(style: $app.choice.style) }
            Choice(title: "You play", selection: $app.choice.side,
                   options: [(.white, StatusWording.name(.white)), (.black, StatusWording.name(.black)), (nil, String(localized: "Either"))])
            TimeChoice(clock: $app.choice.clock, grew: showTime).id("time")
            if app.newGameStart == nil, app.choice.strength != .stockfish, let openings = app.openings { opening(openings) }
        }
        .padding(.vertical, 12)
    }

    private func opening(_ openings: OpeningList) -> some View {
        let name = app.choice.opening.flatMap(openings.name) ?? String(localized: "Their choice")
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        return Button { choosesOpening = true } label: {
            HStack(spacing: 12) {
                layout {
                    Text("Opening").fixedSize()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    Text(verbatim: name).foregroundStyle(Theme.secondary(scheme)).multilineTextAlignment(.trailing).lineLimit(2)
                }
                if typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Theme.secondary(scheme)).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("choose-opening")
    }

    private var strength: some View {
        let strengths = NewGameChoice.Strength.all(shift: app.strength?.shift ?? 0), place = strengths.firstIndex(of: app.choice.strength) ?? 0
        let isStockfish = app.choice.strength == .stockfish
        return VStack(spacing: 6) {
            Text(verbatim: GameWording.name(app.choice.strength))
                .font(.custom(Lettering.face(weight), size: 44, relativeTo: .largeTitle))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityHidden(true)
            Text(isStockfish ? "Full strength, far beyond any person" : "An estimate on Chess.com's rapid scale")
                .font(.subheadline)
                .foregroundStyle(Theme.secondary(scheme))
                .multilineTextAlignment(.center)
            Ruler(count: strengths.count - 1, place: place, tallEvery: 2) { app.choice.strength = strengths[$0] }
                .accessibilityElement()
                .accessibilityLabel(Text("Strength"))
                .accessibilityValue(Text(verbatim: GameWording.name(app.choice.strength)))
                .accessibilityAdjustableAction { direction in
                    app.choice.strength = strengths[min(max(place + (direction == .increment ? 1 : -1), 0), strengths.count - 1)]
                }
                .accessibilityIdentifier("strength")
            if let fair = app.fairOpponent {
                let chosen = app.choice.strength == .about(fair)
                Button { app.choice.strength = .about(fair) } label: {
                    Text("A fair opponent for you: about \(String(fair))").multilineTextAlignment(.center)
                }
                .buttonStyle(QuietButton())
                // It keeps its place, so that nothing moves while you slide along the ruler.
                .opacity(chosen ? 0 : 1)
                .disabled(chosen)
                .accessibilityHidden(chosen)
                .accessibilityIdentifier("fair-opponent")
            }
        }
    }
}

/// Three usual times, and the rest under Other (A-037).
struct TimeChoice: View {
    @Binding var clock: TimeControl?
    var offersNone = true
    /// More choices have come in below, and may need scrolling to.
    let grew: () -> Void
    /// Other stays open once it was pressed, also while one of the usual times is chosen.
    @State private var showsOther = false
    @State private var custom = false
    @Environment(\.colorScheme) private var scheme

    private enum Segment: Hashable { case main(TimeControl), other }

    private var segment: Binding<Segment> {
        Binding {
            if !showsOther, let clock, TimeControl.main.contains(clock) { .main(clock) } else { .other }
        } set: { segment in
            switch segment {
            case .main(let control):
                showsOther = false
                custom = false
                clock = control
            case .other: showsOther = true
            }
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Choice(title: "Time for each side", selection: segment,
                   options: TimeControl.main.map { (.main($0), GameWording.time($0)) } + [(.other, String(localized: "Other"))])
            if segment.wrappedValue == .other {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(TimeControl.other, id: \.self) { control in
                        chip(GameWording.time(control), chosen: !isCustom && clock == control) { custom = false; clock = control }
                    }
                    if offersNone { chip(String(localized: "No clock"), chosen: clock == nil) { custom = false; clock = nil } }
                    chip(String(localized: "Custom"), chosen: isCustom) { custom = true; if clock == nil { clock = .preselected } }
                }
                if isCustom, let clock { CustomTime(control: clock) { self.clock = $0 } }
            }
        }
        .onChange(of: showsOther) { if showsOther { grew() } }
        .onChange(of: custom) { if custom { grew() } }
    }

    private var isCustom: Bool {
        guard let clock else { return false }
        return custom || !(TimeControl.main + TimeControl.other).contains(clock)
    }

    private func chip(_ name: String, chosen: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            Text(verbatim: name)
                .foregroundStyle(chosen ? Theme.chosenText(scheme) : Theme.text(scheme))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(chosen ? Theme.chosen(scheme) : Theme.pill(scheme), in: .rect(cornerRadius: 12))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

private struct CustomTime: View {
    let control: TimeControl
    let choose: (TimeControl) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Stepper(value: Binding { max(control.base / 60, 1) } set: { set(minutes: $0, control.increment) }, in: 1...180) {
                Text("\(max(control.base / 60, 1)) minutes")
            }
            .accessibilityIdentifier("custom-minutes")
            Stepper(value: Binding { control.increment } set: { set(minutes: max(control.base / 60, 1), $0) }, in: 0...60) {
                Text("\(control.increment) seconds added for each move")
            }
            .accessibilityIdentifier("custom-seconds")
        }
        .monospacedDigit()
    }

    private func set(minutes: Int, _ increment: Int) {
        if let control = TimeControl(base: minutes * 60, increment: increment) { choose(control) }
    }
}
