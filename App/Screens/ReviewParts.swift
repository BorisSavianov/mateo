import BoardUI
import ChessCore
import Review
import SwiftUI

/// A board with the pin of the move that led to the position, on the square it reached.
struct PinnedBoard: View {
    let controller: BoardController
    let pin: (square: Square, label: MoveLabel)?
    var framed = false
    var use = BoardView.Use.withoutKeys
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BoardView(controller: controller, style: framed ? .framed : .plain, use: use)
            .overlay {
                GeometryReader { proxy in
                    if let pin {
                        let outer = min(proxy.size.width, proxy.size.height), border = framed ? (outer * 0.045).rounded() : 0
                        let geometry = BoardGeometry(side: outer - 2 * border, flipped: controller.flipped)
                        let square = geometry.frame(of: pin.square), size = geometry.squareSize * 0.48
                        // On the corner of the square, but never over the edge of the board.
                        let x = min(square.maxX - size * 0.2, geometry.side - size / 2), y = max(square.minY + size * 0.2, size / 2)
                        Pin(label: pin.label, size: size)
                            .position(x: (proxy.size.width - outer) / 2 + border + x, y: (proxy.size.height - outer) / 2 + border + y)
                            .transition(reduceMotion ? .opacity : .offset(y: -10).combined(with: .opacity))
                            .id("\(pin.square.name) \(pin.label)")
                    }
                }
                .animation(.easeOut(duration: 0.25), value: pin?.square)
                .allowsHitTesting(false)
            }
    }
}

extension ReviewModel {
    /// The pin for the position after so many half-moves.
    func pin(at place: Int) -> (square: Square, label: MoveLabel)? {
        guard place > 0, place <= done, let label = review?.moves[place - 1].label else { return nil }
        return (line.moves[place - 1].to, label)
    }

    var pins: [Int: MoveLabel] {
        var pins: [Int: MoveLabel] = [:]
        for (index, move) in (review?.moves ?? []).enumerated() { pins[index + 1] = move.label }
        return pins
    }

    /// White's chance after every move done.
    var chances: [Double] { figures.chances(in: line.positions) }

    /// The key moments, with what each is called. Those of a review under way are those found so far.
    var moments: [(place: Int, label: MoveLabel)] {
        (review?.keyMoments ?? []).compactMap { place in
            // Brilliant and Strong wait for the deeper look; until then the moment has no name of its own.
            review?.moves[place - 1].label.map { (place, $0) }
        }
    }

    func title(at place: Int) -> String {
        guard place > 0, place <= notation.count else { return String(localized: "Start of the game") }
        let label = place <= done ? review?.moves[place - 1].label : nil
        return ReviewWording.title(notation[place - 1], label, before: line.positions[place - 1])
    }

    /// The engine's score of a position, as the graph's flag shows it.
    func score(at place: Int) -> String? {
        figures.scores.indices.contains(place) ? figures.scores[place].map { ReviewWording.score($0.best) } : nil
    }
}

/// `13…Rxf2 was a blunder`, with its pin.
struct MoveTitle: View {
    let model: ReviewModel
    let place: Int
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let pin = model.pin(at: place) {
                Pin(label: pin.label, size: 30).alignmentGuide(.firstTextBaseline) { $0.height * 0.75 }
            }
            Text(verbatim: model.title(at: place))
                .font(.custom(Lettering.face(weight), size: 24, relativeTo: .title2))
                .foregroundStyle(Theme.text(scheme))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("move-title")
        }
    }
}

/// Accuracy and how many moves of each kind, for both players.
struct ReviewCounts: View {
    let model: ReviewModel
    @ScaledMetric(relativeTo: .subheadline) private var column = 84
    @Environment(\.colorScheme) private var scheme
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    /// You first, if one of them is you.
    private var sides: [Side] { model.you == .black ? [.black, .white] : [.white, .black] }

    /// "You: 72, About 1000: 82"
    private func row(_ value: (Side) -> String) -> String {
        sides.map { "\(ReviewWording.player($0, model.record, you: model.you)): \(value($0))" }.joined(separator: ", ")
    }

    private var labels: [MoveLabel] {
        let found = Set(model.review?.moves.compactMap(\.label) ?? [])
        return [.brilliant, .strong, .missedWin].filter(found.contains) + [.inaccuracy, .mistake, .blunder]
    }

    private func count(_ label: MoveLabel, _ side: Side) -> Int {
        (model.review?.moves ?? []).enumerated()
            .count { $0.element.label == label && model.line.positions[$0.offset].sideToMove == side }
    }

    private func accuracy(_ side: Side) -> String {
        guard let accuracy = model.review?.accuracy, model.hasFirstPass else { return "–" }
        return (side == .white ? accuracy.white : accuracy.black).formatted(.number.precision(.fractionLength(0)))
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(sides, id: \.self) { side in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: ReviewWording.player(side, model.record, you: model.you)).font(.headline).accessibilityAddTraits(.isHeader)
                        Text("Accuracy \(accuracy(side))")
                        ForEach(labels, id: \.self) { label in
                            HStack(spacing: 8) {
                                Pin(label: label, size: 28)
                                Text(verbatim: "\(ReviewWording.name(label)) \(count(label, side))")
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .foregroundStyle(Theme.text(scheme))
        } else {
            // Each row is read as one: the kind of move, then you, then the other player.
            VStack(spacing: 10) {
                HStack(alignment: .bottom, spacing: 16) {
                    Spacer(minLength: 0)
                    ForEach(sides, id: \.self) { side in
                        Text(verbatim: ReviewWording.player(side, model.record, you: model.you)).font(.subheadline)
                            .foregroundStyle(Theme.secondary(scheme)).multilineTextAlignment(.trailing)
                            .frame(width: column, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: 16) {
                    Text("Accuracy").frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(sides, id: \.self) { side in
                        Text(verbatim: accuracy(side))
                            .font(.custom(Lettering.face(weight), size: 34, relativeTo: .largeTitle))
                            .frame(width: column, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Accuracy, \(row(accuracy))"))
                .accessibilityIdentifier("accuracy")
                ForEach(labels, id: \.self) { label in
                    Divider()
                    HStack(spacing: 16) {
                        HStack(spacing: 10) {
                            Pin(label: label, size: 24)
                            Text(verbatim: ReviewWording.name(label))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(sides, id: \.self) { side in
                            Text(verbatim: "\(count(label, side))")
                                .font(.title3.monospacedDigit())
                                .foregroundStyle(count(label, side) == 0 ? Theme.secondary(scheme) : Theme.text(scheme))
                                .frame(width: column, alignment: .trailing)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(ReviewWording.name(label)), \(row { "\(count(label, $0))" })"))
                }
            }
            .foregroundStyle(Theme.text(scheme))
        }
    }
}
