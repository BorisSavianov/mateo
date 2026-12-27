import ChessCore
import Foundation
import SwiftUI

/// The board: draws what the controller holds and passes it touches, keys and nothing else.
/// The test version times drags through this; the app itself passes nothing.
@MainActor public protocol TouchMeter: AnyObject {
    /// A held piece has moved, for a touch or click made at this time.
    func dragged(touchedAt time: Date)
}

public struct BoardView: View {
    private let meter: (any TouchMeter)?
    public enum Style: Sendable {
        /// Edge to edge, with coordinates in the corners of the outer squares (iPhone).
        case plain
        /// In a leather frame with a brass line and coordinates on it (Mac).
        case framed
    }

    /// What the board answers to.
    public enum Use: Sendable {
        case full
        /// Touches, but no keys: the screen around the board has its own use for them.
        case withoutKeys
        /// Only to look at.
        case picture
    }

    private let controller: BoardController
    private let style: Style
    private let use: Use

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.boardHighContrast) private var highContrast
    @Environment(\.boardHaptics) private var haptics
    @GestureState private var touching = false
    @State private var gestureStarted = false
    @FocusState private var focused: Bool

    public init(controller: BoardController, style: Style = .plain, use: Use = .full, meter: (any TouchMeter)? = nil) {
        self.meter = meter
        self.controller = controller
        self.style = style
        self.use = use
    }

    public var body: some View {
        GeometryReader { proxy in
            let outer = min(proxy.size.width, proxy.size.height)
            // The frame is 4.5% of the whole on each side.
            let border = style == .framed ? (outer * 0.045).rounded() : 0
            let geometry = BoardGeometry(side: outer - 2 * border, flipped: controller.flipped)
            let palette = BoardPalette(scheme: scheme, contrast: highContrast ? .increased : contrast)
            board(geometry, palette)
                .padding(border)
                .background { if style == .framed { BoardFrame(geometry: geometry, border: border, palette: palette) } }
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .sensoryFeedback(trigger: controller.feedback) { _, new in haptics && use != .picture ? new.map { Self.haptic($0.kind) } : nil }
        .onChange(of: controller.announcement) { _, new in
            if let new, use != .picture { AccessibilityNotification.Announcement(new.text).post() }
        }
        // The system can take a touch away without ending the gesture. The state above still resets,
        // and by the next turn of the run loop an ordinary end would have been handled.
        .onChange(of: touching) { _, isTouching in
            guard !isTouching else { return }
            Task { @MainActor in
                guard gestureStarted, !touching else { return }
                gestureStarted = false
                controller.cancelTouch()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { controller.cancelTouch() }
        }
    }

    private func board(_ geometry: BoardGeometry, _ palette: BoardPalette) -> some View {
        let position = controller.game.position
        let targets = controller.targets.mapValues { position.capturedSquare(by: $0[0]) == $0[0].to }
        return ZStack {
            SquaresLayer(geometry: geometry, palette: palette)
            MarksLayer(geometry: geometry, palette: palette, lastMove: controller.lastMove, selected: controller.selected,
                       targets: targets, hover: controller.drag?.over, checked: controller.checkedKing, cursor: controller.cursor, hint: controller.hint,
                       differentiate: differentiate)
            ForEach(controller.notes?.arrows ?? [], id: \.self) { NoteArrow(move: $0, geometry: geometry, palette: palette) }
            if style == .plain { CoordinatesLayer(geometry: geometry, palette: palette, marks: tints) }
            PiecesLayer(geometry: geometry, pieces: controller.pieces, selected: controller.selected,
                        dragged: controller.drag?.from, beatenKing: controller.beatenKing, movedTo: controller.lastMove?.to,
                        slide: controller.slideDuration, outlined: palette.highContrast)
                .accessibilityHidden(true) // the squares of the layer above speak for the pieces
            if let numbers = controller.notes?.numbers { NumbersLayer(numbers: numbers, geometry: geometry) }
            if let hint = controller.hint, let to = hint.to { HintArrow(from: hint.from, to: to, geometry: geometry, palette: palette) }
            if use != .picture { AccessibilityLayer(controller: controller, geometry: geometry) }
        }
        .frame(width: geometry.side, height: geometry.side)
        .contentShape(.rect)
        .gesture(touches(geometry), isEnabled: use != .picture)
        .overlay { FloatingPiece(controller: controller, geometry: geometry, outlined: palette.highContrast) }
        .overlay {
            if let promotion = controller.promotion {
                PromotionStrip(geometry: geometry, palette: palette, promotion: promotion,
                               side: controller.game.position.sideToMove, choose: controller.choose)
            }
        }
        .focusable(use != .picture)
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { key { controller.moveCursor(.up) } }
        .onKeyPress(.downArrow) { key { controller.moveCursor(.down) } }
        .onKeyPress(.leftArrow) { key { controller.moveCursor(.left) } }
        .onKeyPress(.rightArrow) { key { controller.moveCursor(.right) } }
        .onKeyPress(keys: [.return, .space]) { _ in key { controller.activateCursor() } }
        .onKeyPress(.escape) { key { controller.escape() } }
        #if os(macOS)
        // Asking does nothing until the board can take the keys, a moment after it stops being a picture.
        .task(id: use) {
            for _ in 0..<20 where use != .picture && !focused {
                focused = true
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        #endif
    }

    private func key(_ action: () -> Void) -> KeyPress.Result {
        guard use == .full else { return .ignored }
        action()
        return .handled
    }

    /// The squares that carry a tint, and which: later entries lie on top.
    private var tints: [Square: BoardPalette.Mark] {
        var tints: [Square: BoardPalette.Mark] = [:]
        if let move = controller.lastMove { tints[move.from] = .lastMove; tints[move.to] = .lastMove }
        if let square = controller.selected { tints[square] = .selected }
        if let square = controller.checkedKing { tints[square] = .check }
        if let square = controller.drag?.over, controller.targets[square] != nil { tints[square] = .selected }
        return tints
    }

    private func touches(_ geometry: BoardGeometry) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                if !gestureStarted {
                    gestureStarted = true
                    controller.touchBegan(on: geometry.square(at: value.startLocation), at: value.startLocation)
                }
                controller.touchMoved(to: value.location, over: geometry.square(at: value.location))
                if controller.drag != nil { meter?.dragged(touchedAt: value.time) }
            }
            .onEnded { value in
                gestureStarted = false
                controller.touchEnded(on: geometry.square(at: value.location))
            }
    }

    private static func haptic(_ kind: BoardController.Feedback.Kind) -> SensoryFeedback {
        #if os(macOS)
        switch kind {
        case .pickUp: .selection
        case .hover: .alignment
        case .setDown, .capture, .gameOver: .levelChange
        case .check: .warning
        }
        #else
        switch kind {
        case .pickUp, .hover: .selection
        case .setDown: .impact(weight: .light)
        case .capture, .gameOver: .impact(weight: .medium)
        case .check: .warning
        }
        #endif
    }
}

extension EnvironmentValues {
    /// High contrast chosen by hand. The system's Increase Contrast turns it on by itself.
    @Entry public var boardHighContrast = false
    @Entry public var boardHaptics = true
}

/// The Mac's leather frame around the board, with its brass line and coordinates.
struct BoardFrame: View {
    let geometry: BoardGeometry
    let border: CGFloat
    let palette: BoardPalette
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        let outer = geometry.side + 2 * border
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: border * 0.9)
                .fill(LinearGradient(colors: [Color(hex: 0x7E4658), Color(hex: 0x5A2E40)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: .black.opacity(0.3), radius: border * 0.4, y: border * 0.2)
            Rectangle().strokeBorder(palette.brass, lineWidth: 2)
                .frame(width: geometry.side + 4, height: geometry.side + 4)
                .offset(x: border - 2, y: border - 2)
            ForEach(0..<8, id: \.self) { index in
                let left = geometry.square(column: 0, row: index), bottom = geometry.square(column: index, row: 7)
                Text(verbatim: String(left.rank + 1))
                    .position(x: border / 2, y: border + (CGFloat(index) + 0.5) * geometry.squareSize)
                Text(verbatim: String(bottom.name.prefix(1)))
                    .position(x: border + (CGFloat(index) + 0.5) * geometry.squareSize, y: outer - border / 2)
            }
            .font(.custom(Lettering.face(weight), fixedSize: border * 0.5))
            .foregroundStyle(Color(hex: 0xF3E6DE))
        }
        .frame(width: outer, height: outer)
        .accessibilityHidden(true)
    }
}
