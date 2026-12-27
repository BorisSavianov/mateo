import BoardUI
import SwiftUI

/// The page behind everything: plain paper.
struct PageBackground: View {
    var body: some View { Rectangle().fill(.paper).ignoresSafeArea() }
}

/// A line of ink across the page, or down it in a row.
struct Rule: View {
    var thickness = Stroke.hair
    var upright = false

    var body: some View {
        Rectangle().fill(.ink)
            .frame(width: upright ? thickness : nil, height: upright ? nil : thickness)
            .accessibilityHidden(true)
    }
}

/// A chess mark that lands on the page: large first, then its size, like a rubber stamp.
/// Only the mark's scale moves; nothing is laid out again.
struct Stamp: View {
    let mark: String
    var voice = Voice.headline
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(verbatim: mark)
            .voice(voice)
            .foregroundStyle(.hot)
            .lineLimit(1)
            .fixedSize()
            .scaleEffect(landed || reduceMotion ? 1 : 1.6)
            .opacity(landed ? 1 : 0)
            .onAppear { withAnimation(.easeIn(duration: reduceMotion ? Motion.fade : Motion.stamp)) { landed = true } }
            .accessibilityHidden(true)
    }
}
