import SwiftUI

/// The display type: the system's compressed black, so that a very large word still fits a phone.
/// What you read is set in the system's own text styles.
public enum Voice: CaseIterable, Sendable {
    case shout, headline, title, name, clock, bigClock, action

    public var size: CGFloat {
        #if os(macOS)
        switch self {
        case .shout: 210
        case .headline: 64
        case .title: 42
        case .name: 28
        case .clock: 44
        case .bigClock: 104
        case .action: 20
        }
        #else
        switch self {
        case .shout: 132
        case .headline: 52
        case .title: 42
        case .name: 30
        case .clock: 40
        case .bigClock: 76
        case .action: 22
        }
        #endif
    }

    /// The smaller voices leave a step to go up to, for Bold Text.
    func weight(bold: Bool) -> Font.Weight {
        switch self {
        case .shout, .headline, .title, .bigClock: .black
        case .name, .clock: bold ? .black : .heavy
        case .action: bold ? .black : .bold
        }
    }

    var textStyle: Font.TextStyle {
        switch self {
        case .shout, .headline, .title, .bigClock, .clock: .largeTitle
        case .name: .title
        case .action: .body
        }
    }

    /// How far it grows with Dynamic Type: what is already large grows less.
    var growth: CGFloat {
        switch self {
        case .shout, .bigClock: 1.15
        case .headline: 1.3
        case .title, .clock: 1.45
        case .name: 1.7
        case .action: 2.2
        }
    }

    /// The same face at a size of your own, for drawings that don't follow Dynamic Type.
    public static func font(size: CGFloat, weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight).width(.compressed)
    }
}

private struct VoiceModifier: ViewModifier {
    private let voice: Voice
    @ScaledMetric private var scaled: CGFloat
    @Environment(\.legibilityWeight) private var legibility

    init(_ voice: Voice) {
        self.voice = voice
        _scaled = ScaledMetric(wrappedValue: voice.size, relativeTo: voice.textStyle)
    }

    func body(content: Content) -> some View {
        content.font(Voice.font(size: min(scaled, voice.size * voice.growth), weight: voice.weight(bold: legibility == .bold)).monospacedDigit())
    }
}

extension View {
    public func voice(_ voice: Voice) -> some View { modifier(VoiceModifier(voice)) }
}
