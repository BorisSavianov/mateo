import BoardUI
import ChessCore
import Engines
import GameSession
import SwiftUI

/// Strength, style, colour, time and opening on one screen. Everything has a fair default.
struct NewGameScreen: View {
    @Bindable var app: AppModel
    @State private var choosesOpening = false
    @State private var isShort = false
    @State private var scrolls = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.s) {
                Button { app.cancelNewGame() } label: {
                    Image(systemName: "xmark").font(.title3.weight(.heavy)).frame(minWidth: Target.least, minHeight: Target.least).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text("Close"))
                Text("New game").voice(.name)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.bottom, Space.xs)
            .overlay(alignment: .bottom) { Rule(thickness: Stroke.block) }
            ScrollViewReader { page in
                ScrollView {
                    choices { withAnimation(reduceMotion ? nil : .smooth) { page.scrollTo("time", anchor: .center) } }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height > $0.containerSize.height + 1 } action: { scrolls = $1 }
            }
            Button("Start game") { app.startGame() }
                .buttonStyle(MainButton())
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("start-game")
                .padding(.vertical, isShort ? Space.xs : Space.m)
                // A rule where choices pass under the button, so that they don't look broken off.
                .overlay(alignment: .top) { if scrolls { Rule(thickness: Stroke.block) } }
        }
        .onGeometryChange(for: Bool.self) { $0.size.height < Short.screen } action: { isShort = $0 }
        .foregroundStyle(.ink)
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
        VStack(spacing: isShort ? Space.xs : Space.xl) {
            if let start = app.newGameStart {
                Text(start.sideToMove == .white ? "From your position, with White to move" : "From your position, with Black to move")
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("from-position")
            }
            strength
            if app.choice.strength != .stockfish { StyleChoice(style: $app.choice.style, isShort: isShort) }
            Choice(title: "You play", selection: $app.choice.side,
                   options: [(.white, StatusWording.name(.white)), (.black, StatusWording.name(.black)), (nil, String(localized: "Either"))])
            TimeChoice(clock: $app.choice.clock, grew: showTime).id("time")
            if app.newGameStart == nil, app.choice.strength != .stockfish, let openings = app.openings { opening(openings) }
        }
        .padding(.vertical, isShort ? Space.xs : Space.m)
    }

    private func opening(_ openings: OpeningList) -> some View {
        let name = app.choice.opening.flatMap(openings.name) ?? String(localized: "Their choice")
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs)) : AnyLayout(HStackLayout(spacing: Space.m))
        return Button { choosesOpening = true } label: {
            HStack(spacing: Space.m) {
                layout {
                    Text("Opening").voice(.action).fixedSize()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    Text(verbatim: name).foregroundStyle(.soft).multilineTextAlignment(.trailing).lineLimit(2)
                }
                if typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.ink).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: isShort ? Target.least : Target.bar)
            // Close under the times, their own edge is rule enough.
            .overlay(alignment: .top) { if !isShort { Rule() } }
            .overlay(alignment: .bottom) { Rule() }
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
        return VStack(spacing: Space.s) {
            Text(verbatim: GameWording.name(app.choice.strength))
                .voice(isShort ? .title : .headline)
                .foregroundStyle(.hot)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityHidden(true)
            Text(isStockfish ? "Full strength, far beyond any person" : "An estimate on Chess.com's rapid scale")
                .font(.subheadline)
                .foregroundStyle(.soft)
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
        VStack(spacing: Space.m) {
            Choice(title: "Time for each side", selection: segment,
                   options: TimeControl.main.map { (.main($0), GameWording.time($0)) } + [(.other, String(localized: "Other"))])
            if segment.wrappedValue == .other {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: Space.s)], spacing: Space.s) {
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
                .voice(.action)
                .foregroundStyle(chosen ? .paper : .ink)
                .frame(maxWidth: .infinity, minHeight: Target.least)
                .background(chosen ? Tone.ink : .paper, ignoresSafeAreaEdges: [])
                .overlay { Rectangle().strokeBorder(.ink, lineWidth: Stroke.hair) }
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
        VStack(spacing: Space.s) {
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
