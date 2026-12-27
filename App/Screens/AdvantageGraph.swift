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
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize

    private var last: Int { max(count - 1, 1) }

    @ViewBuilder var body: some View {
        // Very large words don't fit on the curve, so they go above and below it.
        let outside = typeSize.isAccessibilitySize
        VStack(spacing: 4) {
            if words, outside { Text("White ahead").frame(maxWidth: .infinity, alignment: .leading) }
            GeometryReader { proxy in
                let width = proxy.size.width, height = proxy.size.height
                let point = { (index: Int) -> CGPoint in
                    CGPoint(x: width * CGFloat(index) / CGFloat(last), y: height * (1 - CGFloat(chances[index]) / 100))
                }
                ZStack(alignment: .topLeading) {
                    curve(point, height: height)
                    Rectangle().fill(Theme.secondary(scheme).opacity(0.35)).frame(height: 1).offset(y: height / 2)
                    if words, !outside {
                        Text("White ahead").padding(.leading, 8).padding(.top, 2)
                        Text("Black ahead").padding(.leading, 8).frame(maxHeight: .infinity, alignment: .bottomLeading).padding(.bottom, 2)
                    }
                    if let place, chances.indices.contains(place) {
                        Rectangle().fill(Theme.main(scheme)).frame(width: 2).offset(x: point(place).x - 1)
                    }
                    ForEach(marks, id: \.place) { mark in
                        if chances.indices.contains(mark.place) {
                            Pin(label: mark.label, size: mark.place == place ? 34 : 24).position(point(mark.place))
                        }
                    }
                    if chances.count < count, let end = chances.indices.last {
                        Circle().fill(Theme.brassLine(scheme)).stroke(Theme.main(scheme), lineWidth: 2)
                            .frame(width: 12, height: 12).position(point(end))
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
        .foregroundStyle(Theme.secondary(scheme))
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
                        flag(tag).alignmentGuide(.leading) { -min(max(middle - $0.width / 2, 0), width - $0.width) }.offset(y: -8)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        if outside, place != nil, let tag { flag(tag).frame(maxWidth: .infinity, alignment: .leading) }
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
            area.fill(LinearGradient(colors: [Theme.main(scheme).opacity(0.35), Theme.main(scheme).opacity(0.12)],
                                     startPoint: .top, endPoint: .bottom))
            line.stroke(Theme.mark(scheme, strong: true), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
    }

    private func flag(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.custom(Lettering.face(weight), size: 15, relativeTo: .footnote))
            .foregroundStyle(scheme == .dark ? Color.black : .white)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Theme.text(scheme), in: .rect(cornerRadius: 6))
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
                             with: .color(Theme.mark(scheme, strong: full).opacity(index < chances.count ? 0.75 : 0.3)))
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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let values = Array(graph), last = CGFloat(max(values.count - 1, 1))
            guard !values.isEmpty else { return }
            let points = values.enumerated().map {
                CGPoint(x: size.width * CGFloat($0.offset) / last, y: 1 + (size.height - 2) * (1 - CGFloat($0.element) / 100))
            }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            context.fill(area, with: .color(Theme.main(scheme).opacity(0.25)))
            context.stroke(Path { $0.move(to: CGPoint(x: 0, y: size.height / 2)); $0.addLine(to: CGPoint(x: size.width, y: size.height / 2)) },
                           with: .color(Theme.secondary(scheme).opacity(0.3)), lineWidth: 0.5)
            context.stroke(line, with: .color(Theme.mark(scheme, strong: true)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
        .frame(width: 64, height: 28)
        .accessibilityHidden(true)
    }
}
