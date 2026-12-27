import ChessCore
import SwiftUI

/// Sixty-four elements that VoiceOver reads and Voice Control names. They don't take touches.
struct AccessibilityLayer: View {
    let controller: BoardController
    let geometry: BoardGeometry
    @Namespace private var rotor

    var body: some View {
        let position = controller.game.position
        let moves = position.legalMoves().filter { controller.selected == nil || $0.from == controller.selected }
        ZStack {
            // In reading order: the top row first, as the board is seen.
            ForEach((0..<64).map { geometry.square(column: $0 % 8, row: $0 / 8) }, id: \.self) { square in
                Color.clear
                    .placed(on: square, geometry)
                    .accessibilityElement()
                    .accessibilityLabel(Text(verbatim: BoardWording.square(square, position.piece(on: square))))
                    .accessibilityValue(Text(verbatim: value(of: square)))
                    .accessibilityInputLabels([Text(verbatim: square.name), Text(verbatim: "\(square.name.prefix(1)) \(square.rank + 1)")])
                    .accessibilityAddTraits(controller.selected == square ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { controller.activate(square) }
                    .accessibilityIdentifier("square-\(square.name)")
                    .accessibilityRotorEntry(id: square, in: rotor)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Chess board", bundle: #bundle))
        .accessibilityRotor(Text("Legal moves", bundle: #bundle)) {
            ForEach(moves.filter { $0.promotion == nil || $0.promotion == .queen }, id: \.self) { move in
                AccessibilityRotorEntry(Text(verbatim: BoardWording.move(move, in: position)), id: move.to, in: rotor)
            }
        }
        .accessibilityRotor(Text("Captures", bundle: #bundle)) {
            ForEach(moves.filter { position.capturedSquare(by: $0) != nil && ($0.promotion == nil || $0.promotion == .queen) }, id: \.self) { move in
                AccessibilityRotorEntry(Text(verbatim: BoardWording.move(move, in: position)), id: move.to, in: rotor)
            }
        }
    }

    private func value(of square: Square) -> String {
        var words: [String] = []
        if controller.selected == square { words.append(String(localized: "selected", bundle: #bundle)) }
        if controller.targets[square] != nil {
            words.append(controller.game.position.piece(on: square) == nil
                ? String(localized: "can move here", bundle: #bundle)
                : String(localized: "can capture", bundle: #bundle))
        }
        if controller.checkedKing == square { words.append(String(localized: "in check", bundle: #bundle)) }
        if controller.lastMove?.from == square || controller.lastMove?.to == square {
            words.append(String(localized: "last move", bundle: #bundle))
        }
        if let number = controller.notes?.numbers[square] { words.append(String(localized: "number \(number)", bundle: #bundle)) }
        return words.joined(separator: ", ")
    }
}
