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
    @State private var out = false

    var body: some View {
        let loud = celebration.kind == .brilliant
        let size = geometry.squareSize
        ZStack {
            ForEach(0..<(loud ? 2 : 1), id: \.self) { ring in
                Ring(center: geometry.center(of: celebration.square), radius: out ? (loud ? geometry.side * 1.2 : size * 2.2) : size * 0.3)
                    .stroke(loud ? palette.color(.hot) : palette.black, lineWidth: out ? Stroke.hair : loud ? Stroke.turn : Stroke.block * 2)
                    .opacity(out ? 0 : 1)
                    // They start as the stamp lands, one after the other.
                    .animation(.easeOut(duration: Motion.ring).delay(Motion.stamp + Double(ring) * Motion.stampGap), value: out)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { out = true }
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
