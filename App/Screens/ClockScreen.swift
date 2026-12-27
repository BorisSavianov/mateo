#if os(iOS)
import BoardUI
import GameSession
import SwiftUI

/// The iPhone beside a real board: two halves, the running one lit (D-047, A-039).
struct ClockScreen: View {
    let app: AppModel
    let model: ClockModel
    @State private var asks = false
    @State private var choosesTime = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                // Upright, the other player sits opposite. On its side, both sit in front of the iPhone.
                ClockHalf(model: model, player: .far, turned: !wide)
                buttons(wide: wide)
                ClockHalf(model: model, player: .near, turned: false)
            }
            .ignoresSafeArea()
        }
        .background(PageBackground())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        #if MATEO_TEST
        .task { if TestHooks.wants(sheet: "times") { choosesTime = true } }
        #endif
        .sensoryFeedback(.impact(weight: .medium), trigger: model.clock.moves) { _, _ in app.haptics }
        .confirmationDialog(Text("Start the clock again?"), isPresented: $asks, titleVisibility: .visible) {
            Button("Start again", role: .destructive) { model.reset() }.accessibilityIdentifier("confirm-reset")
        } message: { Text("Both sides get their full time back.") }
        .sheet(isPresented: $choosesTime) { ClockTimes(control: model.clock.control, underWay: model.clock.isUnderWay) { model.reset($0) } }
        .onChange(of: isRunning, initial: true) { UIApplication.shared.isIdleTimerDisabled = isRunning }
        .onChange(of: scenePhase) { if scenePhase != .active { model.pause() } }
        .onDisappear {
            model.pause()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private var isRunning: Bool { if case .running = model.clock.phase { true } else { false } }

    private func buttons(wide: Bool) -> some View {
        let layout = wide ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            button("Close", "xmark", id: "close-clock") {
                model.pause()
                app.closeClock()
            }
            button("Start again", "arrow.clockwise", id: "reset-clock") {
                if model.clock.isUnderWay {
                    model.pause()
                    asks = true
                } else { model.reset() }
            }
            .disabled(model.clock.phase == .ready)
            button("Pause", "pause.fill", id: "pause-clock") { model.pause() }.disabled(!isRunning)
            button("Times", "gearshape", id: "clock-times") {
                model.pause()
                choosesTime = true
            }
        }
        .padding(wide ? .vertical : .horizontal, 24)
        .frame(width: wide ? 76 : nil, height: wide ? nil : 76)
        .background(Color("Page"))
    }

    private func button(_ name: LocalizedStringKey, _ symbol: String, id: String, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.title2).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
        }
        .buttonStyle(DimmingStyle())
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier(id)
    }
}

/// Dimmed while it can't be pressed.
private struct DimmingStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(Theme.text(scheme)).opacity(enabled ? configuration.isPressed ? 0.55 : 1 : 0.35)
    }
}

/// One player's half. All of it is the button.
private struct ClockHalf: View {
    let model: ClockModel
    let player: ChessClock.Player
    let turned: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    private var lit: Bool {
        switch model.clock.phase { case .running(player), .paused(player): true; default: false }
    }
    private var lost: Bool { model.clock.phase == .over(player) }

    private var moves: Int { model.clock.moves[player.rawValue] }

    private var words: String {
        switch model.clock.phase {
        case .ready: String(localized: "Tap to start the other side")
        case .running(player): String(localized: "Tap when you've moved")
        case .paused(player): String(localized: "Paused. Tap to go on")
        case .over(player): String(localized: "Out of time")
        case .running, .paused, .over: moves == 1 ? String(localized: "1 move") : String(localized: "\(moves) moves")
        }
    }

    var body: some View {
        let reading = model.reading(player)
        Button { model.press(player) } label: {
            VStack(spacing: 8) {
                Text(verbatim: reading.text)
                    .font(.custom(Lettering.face(weight), size: 104, relativeTo: .largeTitle))
                    .foregroundStyle(lit ? Theme.text(scheme) : Theme.secondary(scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                Text(verbatim: words)
                    .font(.title3)
                    .foregroundStyle(lost ? Theme.text(scheme) : lit ? Theme.activeStatus(scheme) : Theme.secondary(scheme))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .rotationEffect(.degrees(turned ? 180 : 0))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background {
            Rectangle().fill(LinearGradient(colors: Theme.tray(lit: lit, scheme), startPoint: .topLeading, endPoint: .bottomTrailing))
                .animation(.easeInOut(duration: 0.2), value: lit)
        }
        .overlay { if lost { Rectangle().strokeBorder(Theme.brassLine(scheme), lineWidth: 5) } }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.press(player) }
        .accessibilityLabel(player == .near ? Text("Your half") : Text("The other half"))
        .accessibilityValue(Text(verbatim: "\(reading.spoken), \(words)"))
        .accessibilityIdentifier(player == .near ? "clock-near" : "clock-far")
    }
}

/// The times of a new game, for the clock.
private struct ClockTimes: View {
    @State var control: TimeControl?
    let underWay: Bool
    let use: (TimeControl) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Spacer()
                Button("Done") { dismiss() }.frame(minWidth: 44, minHeight: 44).contentShape(.rect).buttonStyle(.plain)
            }
            ScrollView { TimeChoice(clock: $control, offersNone: false, grew: {}) }.scrollBounceBehavior(.basedOnSize)
            if underWay {
                Text("The clock starts again with the new times.").font(.subheadline).foregroundStyle(Theme.secondary(scheme)).multilineTextAlignment(.center)
            }
            Button("Use these times") {
                if let control { use(control) }
                dismiss()
            }
            .buttonStyle(MainButton())
            .accessibilityIdentifier("use-times")
        }
        .padding(20)
        .foregroundStyle(Theme.text(scheme))
        .background(PageBackground())
        .presentationDetents([.medium, .large])
    }
}
#endif
