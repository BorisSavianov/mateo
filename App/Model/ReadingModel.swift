import BoardUI
import ChessCore
import Observation
import Review
import Storage

/// "What's the plan?" about one position: from lines a review kept, or from a search of its own.
@MainActor
@Observable
final class ReadingModel {
    enum State: Equatable {
        case closed, searching
        case open(Reading)
        /// Only what the board shows, because the engine couldn't be asked.
        case engineFailed(Reading)
    }

    typealias Ask = @Sendable (Position) async throws -> [ScoredLine]

    /// What a search looks at where nothing was kept, as much as a review's second look.
    static let nodes = 3_000_000, count = 3

    private(set) var state = State.closed
    /// Told as before your answer.
    @ObservationIgnored private var hidesAnswer = false
    @ObservationIgnored private let ask: Ask
    @ObservationIgnored private let isOpening: (Position) -> Bool
    @ObservationIgnored private var search: Task<Void, Never>?

    init(ask: @escaping Ask, isOpening: @escaping (Position) -> Bool) {
        self.ask = ask
        self.isOpening = isOpening
    }

    /// Asks the app's engine.
    convenience init(app: AppModel) {
        self.init(ask: { try await app.judge($0, nodes: Self.nodes, count: Self.count) },
                  isOpening: { Self.inOpening($0, names: app.names) })
    }

    /// The first position, and one the list of openings names.
    static func inOpening(_ position: Position, names: OpeningNames?) -> Bool {
        position == .start || names?.contains(position) == true
    }

    /// What is told, once there is something to tell.
    var shown: Reading? {
        switch state {
        case .open(let reading), .engineFailed(let reading): hidesAnswer ? reading.beforeAnswer : reading
        case .closed, .searching: nil
        }
    }

    var engineFailed: Bool { if case .engineFailed = state { true } else { false } }

    /// The facts' numbers on their squares.
    var notes: BoardController.Notes? {
        shown.map { reading in
            var numbers: [Square: Int] = [:]
            for (index, fact) in reading.facts.enumerated() where numbers[fact.square] == nil { numbers[fact.square] = index + 1 }
            return .init(numbers: numbers)
        }
    }

    /// `onlyIfQuiet` is for a reading nobody asked for: it shows only where plans are what matters.
    func open(_ position: Position, played: Move?, stored: [ScoredLine]?, onlyIfQuiet: Bool = false, hidesAnswer: Bool = false) {
        close()
        self.hidesAnswer = hidesAnswer
        let opening = isOpening(position)
        let read = { (lines: [ScoredLine]) in Reading(position, lines: lines, played: played, inOpeningList: opening) }
        let show = { [unowned self] (reading: Reading) in
            if !onlyIfQuiet || reading.state == .read { state = .open(reading) }
        }
        if let stored { return show(read(stored)) }
        // In check, and in an opening with a name, there is nothing for the engine to add.
        let bare = read([])
        if bare.state != .read { return show(bare) }
        if !onlyIfQuiet { state = .searching }
        search = Task { [ask] in
            let lines = try? await ask(position)
            guard !Task.isCancelled else { return }
            if let lines {
                show(read(lines))
            } else if !onlyIfQuiet {
                state = .engineFailed(bare)
            }
        }
    }

    func close() {
        search?.cancel()
        search = nil
        state = .closed
    }

    func settled() async { await search?.value }
}
