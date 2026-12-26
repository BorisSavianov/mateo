import BoardUI
import ChessCore
import Engines
import GameSession
import SwiftUI

/// Strength, colour and time on one screen. Everything has a fair default.
struct NewGameScreen: View {
    @Bindable var app: AppModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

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
            ScrollView {
                VStack(spacing: 28) {
                    strength
                    Choice(title: "You play", selection: $app.choice.side,
                           options: [(.white, StatusWording.name(.white)), (.black, StatusWording.name(.black)), (nil, String(localized: "Either"))])
                    TimeChoice(clock: $app.choice.clock)
                }
                .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button("Start game") { app.startGame() }
                .buttonStyle(MainButton())
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("start-game")
                .padding(.vertical, 12)
        }
        .foregroundStyle(Theme.text(scheme))
    }

    private var strength: some View {
        let strengths = Array(ComputerOpponent.strengths), place = strengths.firstIndex(of: app.choice.strength) ?? 0
        return VStack(spacing: 6) {
            Text(verbatim: GameWording.strength(app.choice.strength))
                .font(.custom(Lettering.face(weight), size: 44, relativeTo: .largeTitle))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityHidden(true)
            Text("An estimate on Chess.com's rapid scale")
                .font(.subheadline)
                .foregroundStyle(Theme.secondary(scheme))
                .multilineTextAlignment(.center)
            Ruler(count: strengths.count - 1, place: place, tallEvery: 2) { app.choice.strength = strengths[$0] }
                .accessibilityElement()
                .accessibilityLabel(Text("Strength"))
                .accessibilityValue(Text(verbatim: GameWording.strength(app.choice.strength)))
                .accessibilityAdjustableAction { direction in
                    app.choice.strength = strengths[min(max(place + (direction == .increment ? 1 : -1), 0), strengths.count - 1)]
                }
                .accessibilityIdentifier("strength")
        }
    }
}

/// Three usual times, and the rest under Other (A-037).
struct TimeChoice: View {
    @Binding var clock: TimeControl?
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
                    chip(String(localized: "No clock"), chosen: clock == nil) { custom = false; clock = nil }
                    chip(String(localized: "Custom"), chosen: isCustom) { custom = true; if clock == nil { clock = .preselected } }
                }
                if isCustom, let clock { CustomTime(control: clock) { self.clock = $0 } }
            }
        }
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
