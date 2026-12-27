import Accessibility
import BoardUI
import Review
import SwiftUI

/// Who stood better after every move: White's winning chance from the bottom of the graph to the top, with pins on
/// the key moments. VoiceOver can listen to it as an audio graph.
struct AdvantageGraph: View {
    /// White's chance at every position done, from the start on.
    let chances: [Double]
    /// How many positions the game has.
    let count: Int
    /// Key moments, by half-move.
    var marks: [(place: Int, label: MoveLabel)] = []
    /// The position being looked at, and its score in words.
    var place: Int?
    var tag: String?
    var words = true
    /// Of the curve and the ticks under it.
    var height: CGFloat = 120
    var select: ((Int) -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How large the score's flag is, so that no mark stands under it.
    @State private var flagSize = CGSize.zero

    private var last: Int { max(count - 1, 1) }

    @ViewBuilder var body: some View {
        // Very large words don't fit on the curve, so they go above and below it.
        let outside = typeSize.isAccessibilitySize
        VStack(spacing: Space.xs) {
            if words, outside { Text("White ahead").frame(maxWidth: .infinity, alignment: .leading) }
            GeometryReader { proxy in
                let width = proxy.size.width, height = proxy.size.height
                let point = { (index: Int) -> CGPoint in
                    CGPoint(x: width * CGFloat(index) / CGFloat(last), y: height * (1 - CGFloat(chances[index]) / 100))
                }
                ZStack(alignment: .topLeading) {
                    curve(point, height: height)
                    Rule().offset(y: height / 2)
                    if words, !outside {
                        Text("White ahead").padding(.leading, Space.s).padding(.top, Space.xs)
                        Text("Black ahead").padding(.leading, Space.s).frame(maxHeight: .infinity, alignment: .bottomLeading).padding(.bottom, Space.xs)
                    }
                    if let place, chances.indices.contains(place) {
                        Rectangle().fill(.hot).frame(width: Stroke.block).offset(x: point(place).x - Stroke.block / 2)
                    }
                    let shown = marks.filter { chances.indices.contains($0.place) }
                    // The chosen mark is larger, so it keeps a little further from the score.
                    let score = outside ? nil : flagRect(width: width)?.insetBy(dx: 0, dy: -Space.xs)
                    ForEach(Array(zip(shown, Self.places(shown.map { point($0.place) }, size: 24, height: height, avoid: score))), id: \.0.place) { mark, at in
                        Pin(label: mark.label, size: mark.place == place ? 34 : 24).position(at)
                    }
                    if chances.count < count, let end = chances.indices.last {
                        Rectangle().fill(.hot)
                            .frame(width: 10, height: 10).position(point(end))
                    }
                }
                .contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    let index = Int((value.location.x / max(width, 1) * CGFloat(last)).rounded())
                    select?(min(max(index, 0), max(chances.count - 1, 0)))
                }, isEnabled: select != nil)
            }
            .frame(height: height - 16)
            ticks
            if words, outside { Text("Black ahead").frame(maxWidth: .infinity, alignment: .leading) }
        }
        .font(.footnote)
        .foregroundStyle(.soft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Advantage graph"))
        .accessibilityValue(Text(verbatim: summary))
        .accessibilityChartDescriptor(Audio(chances: chances))
        .accessibilityIdentifier("advantage-graph")
        // The score is read by itself, so it isn't a part of the graph.
        .overlay(alignment: .topLeading) {
            if !outside, let place, chances.indices.contains(place), let tag {
                GeometryReader { proxy in
                    // Over the line, but never past the ends. The flag keeps its own size.
                    let width = proxy.size.width, middle = width * CGFloat(place) / CGFloat(last)
                    ZStack(alignment: .topLeading) {
                        Color.clear
                        flag(tag)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { flagSize = $0 }
                            .alignmentGuide(.leading) { -min(max(middle - $0.width / 2, 0), width - $0.width) }.offset(y: -Space.s)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        if outside, place != nil, let tag { flag(tag).frame(maxWidth: .infinity, alignment: .leading) }
    }

    /// Where the score's flag lies, once it has been measured.
    private func flagRect(width: CGFloat) -> CGRect? {
        guard let place, chances.indices.contains(place), tag != nil, flagSize.width > 0 else { return nil }
        let middle = width * CGFloat(place) / CGFloat(last)
        return CGRect(x: min(max(middle - flagSize.width / 2, 0), width - flagSize.width), y: -Space.s,
                      width: flagSize.width, height: flagSize.height)
    }

    /// Where the marks stand: on the curve, or moved up or down where one would bury the mark before it, or
    /// stand under the score.
    static func places(_ points: [CGPoint], size: CGFloat, height: CGFloat, avoid: CGRect? = nil) -> [CGPoint] {
        points.reduce(into: []) { placed, point in
            var tries = [point.y] + [1, -1, 2, -2, 3, -3].map { point.y + CGFloat($0) * size }
            if let avoid { tries.insert(avoid.maxY + size / 2, at: 1) } // just under the score
            let moved = tries.lazy.map { CGPoint(x: point.x, y: $0) }.first { candidate in
                let mark = CGRect(x: candidate.x - size / 2, y: candidate.y - size / 2, width: size, height: size)
                return (candidate.y == point.y || (0...height).contains(candidate.y))
                    && avoid.map { !mark.intersects($0) } != false
                    && placed.allSatisfy { hypot($0.x - candidate.x, $0.y - candidate.y) >= size * 0.85 }
            }
            placed.append(moved ?? point)
        }
    }

    private func curve(_ point: @escaping (Int) -> CGPoint, height: CGFloat) -> some View {
        let line = Path { path in
            guard !chances.isEmpty else { return }
            path.addLines(chances.indices.map(point))
        }
        var area = line
        if let end = chances.indices.last {
            area.addLine(to: CGPoint(x: point(end).x, y: height))
            area.addLine(to: CGPoint(x: point(0).x, y: height))
            area.closeSubpath()
        }
        return ZStack {
            area.fill(.ink.opacity(0.14))
            line.stroke(.ink, style: StrokeStyle(lineWidth: Stroke.block, lineJoin: .miter))
        }
    }

    private func flag(_ text: String) -> some View {
        Text(verbatim: text)
            .voice(.action)
            .foregroundStyle(.paper)
            .padding(.horizontal, Space.s)
            .background(.ink, ignoresSafeAreaEdges: [])
            .accessibilityLabel(Text("Score \(text)"))
            .accessibilityIdentifier("score")
    }

    /// A mark for each position, taller at each full move, and fainter for what is still to come.
    private var ticks: some View {
        Canvas { context, size in
            for index in 0..<count {
                let x = (size.width - 2) * CGFloat(index) / CGFloat(last), full = index.isMultiple(of: 2)
                let tall: CGFloat = full ? size.height : size.height * 0.55
                context.fill(Path(CGRect(x: x, y: (size.height - tall) / 2, width: 2, height: tall)),
                             with: .color((full ? Tone.ink : .soft).color(scheme, contrast).opacity(index < chances.count ? 1 : 0.35)))
            }
        }
        .frame(height: 12)
    }

    private var summary: String {
        guard let end = chances.last else { return String(localized: "Nothing yet") }
        let side = end > 55 ? String(localized: "White ahead") : end < 45 ? String(localized: "Black ahead") : String(localized: "Level")
        return String(localized: "\(side) after \((chances.count) / 2) moves")
    }

    private struct Audio: AXChartDescriptorRepresentable {
        let chances: [Double]

        func makeChartDescriptor() -> AXChartDescriptor {
            let moves = AXNumericDataAxisDescriptor(title: String(localized: "Move"), range: 0...Double(max(chances.count - 1, 1)) / 2,
                                                    gridlinePositions: []) { String(localized: "Move \(Int($0.rounded(.up)))") }
            let chance = AXNumericDataAxisDescriptor(title: String(localized: "White's winning chance"), range: 0...100,
                                                     gridlinePositions: [50]) { String(localized: "\(Int($0)) out of 100") }
            let points = chances.enumerated().map { AXDataPoint(x: Double($0.offset) / 2, y: $0.element) }
            return AXChartDescriptor(title: String(localized: "Advantage graph"), summary: nil, xAxis: moves, yAxis: chance,
                                     additionalAxes: [], series: [AXDataSeriesDescriptor(name: String(localized: "White"),
                                                                                          isContinuous: true, dataPoints: points)])
        }
    }
}

/// The small graph beside a game in the Games list, from the bytes the lists keep.
struct SmallGraph: View {
    let graph: Data
    /// On the chosen line, which is solid ink.
    var chosen = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Canvas { context, size in
            let values = Array(graph), last = CGFloat(max(values.count - 1, 1))
            guard !values.isEmpty else { return }
            let ink = (chosen ? Tone.paper : .ink).color(scheme, contrast)
            let points = values.enumerated().map {
                CGPoint(x: size.width * CGFloat($0.offset) / last, y: 1 + (size.height - 2) * (1 - CGFloat($0.element) / 100))
            }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            context.fill(area, with: .color(ink.opacity(0.18)))
            context.stroke(Path { $0.move(to: CGPoint(x: 0, y: size.height / 2)); $0.addLine(to: CGPoint(x: size.width, y: size.height / 2)) },
                           with: .color(ink.opacity(0.5)), lineWidth: 1)
            context.stroke(line, with: .color(ink), lineWidth: 2)
        }
        .frame(width: 64, height: 28)
        .accessibilityHidden(true)
    }
}
