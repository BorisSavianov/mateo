import SwiftUI

/// A move worth stopping for. Its square floods with colour and lets go. A brilliant one fills it with vermilion and
/// sends two rings across the board; a strong one sends one of ink, and not far. Only to look at: nothing waits for it.
struct CelebrationFlood: View {
    let celebration: BoardController.Celebration
    let geometry: BoardGeometry
    let palette: BoardPalette
    @State private var gone = false

    var body: some View {
        Rectangle()
            .fill(celebration.kind == .brilliant ? palette.color(.hot) : palette.black)
            .opacity(gone ? 0 : celebration.kind == .brilliant ? 0.9 : 0.45)
            .placed(on: celebration.square, geometry)
            .frame(width: geometry.side, height: geometry.side)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeIn(duration: Motion.celebrate)) { gone = true } }
    }
}

/// The rings lie over the pieces.
struct CelebrationRings: View {
    let celebration: BoardController.Celebration
    let geometry: BoardGeometry
    let palette: BoardPalette

    var body: some View {
        let loud = celebration.kind == .brilliant
        ZStack {
            // They start as the stamp lands, one after the other.
            ForEach(0..<(loud ? 2 : 1), id: \.self) { ring in
                Wave(center: geometry.center(of: celebration.square), near: geometry.squareSize * 0.3,
                     far: loud ? geometry.side * 1.2 : geometry.squareSize * 2.2, width: loud ? Stroke.turn : Stroke.block * 2,
                     colour: loud ? palette.color(.hot) : palette.black, after: Motion.stamp + Double(ring) * Motion.stampGap)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One ring going out. Before its turn there is nothing to see.
private struct Wave: View {
    let center: CGPoint
    let near, far, width: CGFloat
    let colour: Color
    let after: Double
    @State private var started = false
    @State private var out = false

    var body: some View {
        ZStack {
            Color.clear
            if started {
                Ring(center: center, radius: out ? far : near)
                    .stroke(colour, lineWidth: out ? Stroke.hair : width)
                    .opacity(out ? 0 : 1)
                    .onAppear { withAnimation(.easeOut(duration: Motion.ring)) { out = true } }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(after))
            started = true
        }
    }
}

private struct Ring: Shape {
    let center: CGPoint
    var radius: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    nonisolated func path(in _: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

/// The board jumps as a `!!` lands on it.
struct Jolt: ViewModifier {
    let count: Int
    let height: CGFloat

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat.zero, trigger: count) { view, offset in
            view.offset(y: offset)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0, duration: Motion.stamp)
                LinearKeyframe(height, duration: Motion.jolt / 4)
                LinearKeyframe(-height * 0.6, duration: Motion.jolt / 4)
                LinearKeyframe(height * 0.25, duration: Motion.jolt / 4)
                LinearKeyframe(0, duration: Motion.jolt / 4)
            }
        }
    }
}
