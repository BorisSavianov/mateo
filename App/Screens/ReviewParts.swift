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
                        let outer = min(proxy.size.width, proxy.size.height), border = framed ? Stroke.block : 0
                        let geometry = BoardGeometry(side: outer - 2 * border, flipped: controller.flipped)
                        let square = geometry.frame(of: pin.square), size = geometry.squareSize * 0.48
                        // On the corner of the square, but never over the edge of the board.
                        let x = min(square.maxX - size * 0.2, geometry.side - size / 2), y = max(square.minY + size * 0.2, size / 2)
                        let at = CGPoint(x: (proxy.size.width - outer) / 2 + border + x, y: (proxy.size.height - outer) / 2 + border + y)
                        // What is placed fills the whole of the board's space, so it grows from the pin and not its middle.
                        let anchor = UnitPoint(x: at.x / proxy.size.width, y: at.y / proxy.size.height)
                        Pin(label: pin.label, size: size)
                            .position(at)
                            // Stamped: it starts large and lands at its size.
                            .transition(reduceMotion ? .opacity : .scale(scale: pin.label.landsFrom, anchor: anchor).combined(with: .opacity))
                            .id("\(pin.square.name) \(pin.label)")
                    }
                }
                .animation(.easeIn(duration: Motion.stamp), value: pin?.square)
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
    /// On a short screen, so that the reason under it has room.
    var oneLine = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            if let pin = model.pin(at: place) {
                Pin(label: pin.label, size: 40).alignmentGuide(.firstTextBaseline) { $0.height * 0.75 }
            }
            Text(verbatim: model.title(at: place))
                .voice(.name)
                .lineLimit(oneLine ? 1 : nil)
                .minimumScaleFactor(oneLine ? 0.6 : 1)
                .foregroundStyle(.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("move-title")
        }
    }
}

/// Accuracy and how many moves of each kind, for both players.
struct ReviewCounts: View {
    let model: ReviewModel
    /// Beside a board in a narrow window, the number columns give the names their room.
    var narrow = false
    @ScaledMetric(relativeTo: .subheadline) private var wide = 84
    private var column: CGFloat { narrow ? wide * 2 / 3 : wide }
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
            VStack(alignment: .leading, spacing: Space.l) {
                ForEach(sides, id: \.self) { side in
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text(verbatim: ReviewWording.player(side, model.record, you: model.you)).font(.headline).accessibilityAddTraits(.isHeader)
                        Text("Accuracy \(accuracy(side))")
                        ForEach(labels, id: \.self) { label in
                            HStack(spacing: Space.s) {
                                Pin(label: label, size: 28)
                                Text(verbatim: "\(ReviewWording.name(label)) \(count(label, side))")
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .foregroundStyle(.ink)
        } else {
            // Each row is read as one: the kind of move, then you, then the other player.
            VStack(spacing: Space.s) {
                HStack(alignment: .bottom, spacing: Space.l) {
                    Spacer(minLength: 0)
                    ForEach(sides, id: \.self) { side in
                        Text(verbatim: ReviewWording.player(side, model.record, you: model.you)).font(.subheadline)
                            .foregroundStyle(.soft).multilineTextAlignment(.trailing)
                            .frame(width: column, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: Space.l) {
                    Text("Accuracy").frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(sides, id: \.self) { side in
                        // Not known yet is said the way a score sheet says it.
                        Text(verbatim: accuracy(side) == "–" ? "?" : accuracy(side))
                            .voice(.clock)
                            .frame(width: column, alignment: .trailing)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Accuracy, \(row(accuracy))"))
                .accessibilityIdentifier("accuracy")
                ForEach(labels, id: \.self) { label in
                    Rule()
                    HStack(spacing: Space.l) {
                        HStack(spacing: Space.s) {
                            Pin(label: label, size: 24)
                            Text(verbatim: ReviewWording.name(label))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(sides, id: \.self) { side in
                            Text(verbatim: "\(count(label, side))")
                                .voice(.action)
                                .foregroundStyle(count(label, side) == 0 ? .soft : .ink)
                                .frame(width: column, alignment: .trailing)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(ReviewWording.name(label)), \(row { "\(count(label, $0))" })"))
                }
            }
            .foregroundStyle(.ink)
        }
    }
}
