import BoardUI
import ChessCore
import SwiftUI

/// One side's band: who it is, what is happening, the clock and what they have taken. Yours is the large one,
/// and it floods when your turn arrives.
struct Tray: View {
    let side: Side
    let status: String
    let captured: [PieceKind]
    let active: Bool
    /// The edge that touches the board. The bar there marks the side to move, and how much time is left.
    let boardEdge: VerticalEdge?
    /// nil is the side's own name.
    var name: String?
    var clock: GameClock?
    /// Slimmer, on a small screen.
    var slim = false
    /// Your own band during a game: the words large, the clock larger.
    var large = false
    /// A chess mark for how things stand, such as `+` or `#`.
    var stamp: String?
    /// You are doing something, so nothing shouts.
    var busy = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flooded = false
    @State private var arrivals = 0

    private var ink: Tone { flooded ? .onHot : .ink }
    private var quiet: Tone { flooded ? .onHot : .soft }

    var body: some View {
        HStack(alignment: large ? .top : .center, spacing: Space.m) {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: spoken))
                .accessibilityIdentifier("tray-\(side == .white ? "white" : "black")")
            if !large, let clock { ClockFace(clock: clock, side: side, style: active ? .ink : .soft) }
        }
        .padding(.horizontal, Space.margin)
        .padding(.vertical, slim ? Space.xs : Space.s)
        .frame(maxWidth: .infinity, maxHeight: large ? .infinity : nil, alignment: boardEdge == .bottom ? .bottom : .top)
        // The colour lands at once, with the pale words, and only its leaving is animated. Animating the words
        // too would redraw them on every frame.
        .background {
            Rectangle().fill(.hot).opacity(flooded ? 1 : 0)
                .animation(flooded ? nil : .easeOut(duration: Motion.floodOut), value: flooded)
        }
        .overlay(alignment: boardEdge == .top ? .top : .bottom) {
            if boardEdge != nil { TurnBar(clock: clock, side: side, active: active) }
        }
        .onChange(of: active) { _, now in
            if now, large, !reduceMotion { arrivals += 1 } else { flooded = false }
        }
        .onChange(of: busy) { _, now in if now { flooded = false } }
        .task(id: arrivals) {
            guard arrivals > 0, active else { return }
            flooded = true
            try? await Task.sleep(for: .seconds(Motion.floodHold))
            if !Task.isCancelled { flooded = false }
        }
    }

    @ViewBuilder private var content: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xs) { title; words }
                    .frame(maxWidth: .infinity, alignment: .leading)
                if large, let clock { ClockFace(clock: clock, side: side, style: ink, voice: .clock) }
                if clock == nil { taken(height: Target.least) } // in a game they are under More
            }
        } else if large {
            // The words first, then your clock as large as there is room for.
            ViewThatFits(in: .vertical) {
                yours(words: .headline, clock: .bigClock)
                yours(words: .title, clock: .clock)
                inARow
            }
        } else {
            // The taken pieces stand beside the words. When they would squeeze the words,
            // they move up beside the name, and the words get a line of their own.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s) {
                    VStack(alignment: .leading, spacing: 0) { title; words }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    taken(height: 30)
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: Space.s) {
                        title.fixedSize()
                        Spacer(minLength: 0)
                        taken(height: 24)
                    }
                    words
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// "Your move, 3 points ahead" is said large as far as the comma, and the rest beside your clock.
    private var said: (head: String, rest: String?) {
        guard let comma = status.range(of: ", ") else { return (status, nil) }
        return (String(status[..<comma.lowerBound]), String(status[comma.upperBound...]))
    }

    private func yours(words voice: Voice, clock clockVoice: Voice) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                if let stamp { Stamp(mark: stamp, voice: voice).id(stamp) }
                Text(verbatim: status.isEmpty ? " " : Self.sentence(said.head))
                    .voice(voice)
                    .foregroundStyle(flooded ? Tone.onHot : active ? .hot : .ink)
                    // A few words shrink to fit one line rather than wrap.
                    .lineLimit(said.head.count <= 18 ? 1 : 2)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .bottom, spacing: Space.s) {
                if let clock { ClockFace(clock: clock, side: side, style: active || flooded ? ink : .soft, voice: clockVoice) }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: Space.xs) {
                    if let rest = said.rest { Text(verbatim: rest).font(.subheadline).foregroundStyle(quiet).multilineTextAlignment(.trailing) }
                    taken(height: 30)
                }
            }
        }
    }

    /// Where there's no height for two rows: the words, what you have taken and your clock beside each other.
    private var inARow: some View {
        HStack(spacing: Space.s) {
            if let stamp { Stamp(mark: stamp, voice: .name).id(stamp) }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: status.isEmpty ? " " : Self.sentence(said.head))
                    .voice(.name)
                    .foregroundStyle(flooded ? Tone.onHot : active ? .hot : .ink)
                    // A hint's idea is a sentence, and takes a second line where nothing else needs it.
                    .lineLimit(said.head.count <= 30 || said.rest != nil ? 1 : 2)
                    .minimumScaleFactor(0.6)
                if let rest = said.rest { Text(verbatim: rest).font(.subheadline).foregroundStyle(quiet).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            taken(height: 24)
            if let clock { ClockFace(clock: clock, side: side, style: active || flooded ? ink : .soft) }
        }
    }

    /// The words as a sentence in the voice: "Your move."
    static func sentence(_ words: String) -> String {
        guard let last = words.last, last.isLetter || last.isNumber else { return words }
        return words + "."
    }

    private var title: some View {
        Text(verbatim: name ?? StatusWording.name(side))
            .voice(.name)
            .foregroundStyle(ink)
    }

    @ViewBuilder private var words: some View {
        if status.isEmpty {
            Text(verbatim: " ").font(.subheadline).hidden() // only holds the band's height
        } else {
            HStack(spacing: Space.xs) {
                if let stamp { Stamp(mark: stamp, voice: .name).id(stamp) }
                // At the largest sizes there is no headline below, so whose move it is speaks in the voice here.
                if typeSize.isAccessibilitySize && active {
                    Text(status).voice(.name).foregroundStyle(.hot)
                } else {
                    Text(status).font(.subheadline).foregroundStyle(active ? ink : quiet)
                }
            }
        }
    }

    private func taken(height: CGFloat) -> some View {
        // Each piece overlaps the next, and more so where room is short.
        HStack(spacing: 0) {
            ForEach(Array(captured.enumerated()), id: \.offset) { _, kind in
                PieceMark(kind)
                    .frame(width: height, height: height)
                    .frame(minWidth: 8, maxWidth: height * 0.55)
            }
        }
        .foregroundStyle(quiet)
        .accessibilityHidden(true)
    }

    private var spoken: String {
        var parts = [name ?? StatusWording.name(side), status]
        if !captured.isEmpty {
            parts.append(String(localized: "taken: \(captured.map(BoardWording.name).formatted(.list(type: .and)))"))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// One side's clock. Only this and the bar redraw while it runs.
struct ClockFace: View {
    let clock: GameClock
    let side: Side
    let style: Tone
    var voice = Voice.clock

    var body: some View {
        if let reading = clock.frame(side) {
            ClockDigits(text: reading.room, style: style, voice: voice).hidden()
                .overlay(alignment: .leading) { RunningDigits(clock: clock, side: side, style: style, voice: voice) }
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(StatusWording.name(side))'s clock"))
                .accessibilityValue(Text(verbatim: reading.spoken))
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("clock-\(side == .white ? "white" : "black")")
        }
    }
}

/// The only part that redraws ten times a second.
private struct RunningDigits: View {
    let clock: GameClock
    let side: Side
    let style: Tone
    let voice: Voice

    var body: some View {
        if let text = clock[side]?.text { ClockDigits(text: text, style: style, voice: voice) }
    }
}

private struct ClockDigits: View {
    let text: String
    let style: Tone
    let voice: Voice

    var body: some View {
        Text(verbatim: text)
            .voice(voice)
            .monospacedDigit() // also where a small band gives the clock a smaller voice
            .foregroundStyle(style)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// The bar between a band and the board. Heavy and `hot` for the side to move, a thin rule for the other;
/// with a clock it shows the time that is left.
struct TurnBar: View {
    let clock: GameClock?
    let side: Side
    let active: Bool

    var body: some View {
        let share = clock?.frame(side)?.share
        // A clock's bar lies on a track, so that a short one doesn't read as a broken rule.
        Rectangle().fill(active || share != nil ? Tone.wash : .paper)
            .frame(height: active ? Stroke.turn : Stroke.block)
            .overlay(alignment: .leading) {
                Rectangle().fill(active ? Tone.hot : .ink)
                    .scaleEffect(x: share ?? 1, anchor: .leading)
            }
            .animation(.easeOut(duration: Motion.turnBar), value: active)
            .accessibilityHidden(true)
    }
}
