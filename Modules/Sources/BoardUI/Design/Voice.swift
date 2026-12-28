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
        // No ceiling: Apple's audit reports a type that stops growing as only partly following the text size.
        let font = Voice.font(size: scaled, weight: voice.weight(bold: legibility == .bold))
        // Equal-width figures where they run or stand in columns. In words they would read as "1 7 moves".
        content.font(voice == .shout || voice == .clock || voice == .bigClock ? font.monospacedDigit() : font)
    }
}

extension View {
    public func voice(_ voice: Voice) -> some View { modifier(VoiceModifier(voice)) }
}
