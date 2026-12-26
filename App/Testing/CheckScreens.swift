#if MATEO_TEST && os(iOS)
import BoardUI
import ChessCore
import SwiftUI

struct PieceCheckScreen: View {
    @State private var check = PieceCheck(seed: .random(in: 0 ... .max))
    @State private var looking = false
    @State private var board: BoardController?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            if let question = check.current {
                Text(verbatim: "\(check.number) of \(check.count)").font(.headline)
                ZStack {
                    if looking, let board {
                        BoardView(controller: board)
                            .allowsHitTesting(false)
                            .overlay { marker(on: question.square) }
                    } else {
                        Text(verbatim: "Which piece was marked?").font(.title3)
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                    ForEach(PieceKind.allCases.reversed(), id: \.self) { kind in
                        Button {
                            check.answer(kind)
                        } label: {
                            Text(verbatim: String(describing: kind).capitalized).frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .disabled(looking)
                        .accessibilityIdentifier("answer-\(kind)")
                    }
                }
                .padding(.horizontal)
            } else if let outcome = check.outcome {
                report(outcome)
            }
            Button { dismiss() } label: { Text(verbatim: "Close") }.padding(.top)
        }
        // Each position is shown for two seconds, then taken away.
        .task(id: check.number) {
            guard let question = check.current else { return }
            looking = false
            board = BoardController(game: Game(start: question.position))
            try? await Task.sleep(for: .seconds(0.7))
            looking = true
            try? await Task.sleep(for: .seconds(2))
            looking = false
        }
    }

    private func marker(on square: Square) -> some View {
        GeometryReader { proxy in
            let geometry = BoardGeometry(side: min(proxy.size.width, proxy.size.height), flipped: false)
            let frame = geometry.frame(of: square)
            Rectangle()
                .strokeBorder(.white, lineWidth: 3)
                .overlay { Rectangle().strokeBorder(.black, lineWidth: 1).padding(3) }
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
    }

    private func report(_ outcome: PieceCheck.Outcome) -> some View {
        VStack(spacing: 12) {
            Text(verbatim: outcome.passed ? "Passed" : "Not passed").font(.largeTitle)
            Text(verbatim: "Named at first: \(outcome.namedFirst) of \(PieceCheck.firstRound)")
            if outcome.returned > 0 {
                Text(verbatim: "Named when it came back: \(outcome.namedOnReturn) of \(outcome.returned)")
                Text(verbatim: check.missedPieces.map {
                    "\($0.piece.side) \($0.piece.kind) on a \($0.onDark ? "dark" : "light") square"
                }.joined(separator: "\n"))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

struct DragCheckScreen: View {
    @State private var meter = DragMeter()
    @State private var board = BoardController()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text(verbatim: "Drag pieces around until the count reaches \(DragMeter.wanted).")
                .multilineTextAlignment(.center)
            Text(verbatim: "\(meter.shownCount) of \(DragMeter.wanted)").font(.title2).monospacedDigit()
            BoardView(controller: board, meter: meter)
            if let results = meter.results {
                Text(verbatim: String(format: "Median %.0f ms, 95 in 100 within %.0f ms\nLongest %.0f ms, %d over 100 ms",
                                      results.median, results.ninetyFifth, results.longest, results.over100))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("drag-results")
            }
            HStack(spacing: 32) {
                Button { board.restart(); meter.start() } label: { Text(verbatim: "Start over") }
                Button { dismiss() } label: { Text(verbatim: "Close") }
            }
        }
        .padding(.vertical)
        .onAppear { meter.start() }
        .onDisappear { meter.stop() }
    }
}
#endif
