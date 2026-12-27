import CStockfish
import ChessCore
import CryptoKit
import Foundation

public struct SearchResult: Sendable, Equatable {
    public enum Score: Sendable, Equatable {
        /// For the side to move.
        case centipawns(Int)
        /// Half-moves to mate, negative if the side to move is being mated.
        case mate(Int)
    }

    /// One of the best moves with what follows it.
    public struct Line: Sendable, Equatable {
        /// For the side to move.
        public let score: Score
        public let moves: [Move]
    }

    public let best: Move
    /// The first line's.
    public let score: Score
    public let depth: Int
    public let nodes: Int
    /// As many as were asked for, or as there are legal moves, best first.
    public let lines: [Line]
}

public enum EngineError: Error, Equatable {
    case networkMissing, networkAltered
    /// Stockfish wouldn't take the position, so nothing was searched.
    case refused
    /// There is no move to find: the game in this position is over.
    case noMove
    case closed
}

/// Stockfish 19 with one thread for each search, sharing one copy of its network.
///
/// Four rules keep it from closing the app: the network file is checked first, only possible positions
/// are sent, each search gets one thread and a small table, and your game goes before a review.
public actor Stockfish {
    public static let networkName = "nn-1a298aa575a0.nnue"
    static let fingerprint = "1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2"
    /// Megabytes of table for each search.
    static let tableSize: Int32 = 16

    /// For the memory measurement only: whether closing gives the large blocks back to the system.
    public static func setGivesMemoryBack(_ on: Bool) { msf_set_giveback(on) }

    /// One of Stockfish's searches, with a queue of its own, because a search blocks its thread until done.
    private final class Searcher: @unchecked Sendable {
        let handle: UnsafeMutableRawPointer
        let queue = DispatchQueue(label: "stockfish", qos: .userInitiated)

        init(network: UnsafeMutableRawPointer) {
            handle = msf_searcher_new(network, Stockfish.tableSize, QOS_CLASS_USER_INITIATED.rawValue)
        }
    }

    private var network: UnsafeMutableRawPointer?
    /// How many searches may run side by side. Each is set up when it's first needed and then kept.
    private let most: Int
    /// A game sets up just one, which keeps playing within its limit for memory. A review may use all.
    private static let mostInAGame = 1
    private var idle: [Searcher] = []
    private var busy: [ObjectIdentifier: Searcher] = [:]
    private var queue = SearchQueue<CheckedContinuation<Searcher, any Error>>()
    private var emptied: [CheckedContinuation<Void, Never>] = []
    private var closed = false

    public init(network url: URL, searches: Int = 1) throws {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { throw EngineError.networkMissing }
        let found = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard found == Self.fingerprint, let network = msf_network_load(url.path(percentEncoded: false)) else {
            throw EngineError.networkAltered
        }
        self.network = network
        most = max(1, searches)
        idle = [Searcher(network: network)]
    }

    /// Searches so many positions, or as many as fit into `limit`. `lines` is how many of the best moves to report,
    /// up to three. `saving` keeps the search on the efficient cores: it takes about three times as long and uses
    /// about a third of the energy, with the same answer.
    public func search(_ position: Position, nodes: Int, lines: Int = 1, within limit: Duration? = nil,
                       priority: SearchPriority = .game, saving: Bool = false) async throws -> SearchResult {
        guard !position.legalMoves().isEmpty else { throw EngineError.noMove }
        return try await search(fen: position.fen, nodes: nodes, lines: lines, within: limit, priority: priority, saving: saving)
    }

    /// Below `search(_:)` so that a test can offer a position ChessCore couldn't make.
    func search(fen: String, nodes: Int, lines: Int = 1, within limit: Duration? = nil, priority: SearchPriority = .game,
                saving: Bool = false) async throws -> SearchResult {
        try Task.checkCancellation()
        let searcher = try await free(priority: priority)
        defer { release(searcher) }
        try Task.checkCancellation() // it may have waited for its turn
        msf_searcher_ready(searcher.handle)
        let alarm = limit.map { limit in
            Task {
                try await Task.sleep(for: limit)
                ring(searcher)
            }
        }
        defer { alarm?.cancel() }
        let qos = (saving ? QOS_CLASS_UTILITY : QOS_CLASS_USER_INITIATED).rawValue
        let found: MSFResult? = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                searcher.queue.async {
                    var result = MSFResult()
                    let taken = msf_searcher_search(searcher.handle, fen, UInt64(nodes), Int32(lines), qos, &result)
                    continuation.resume(returning: taken ? result : nil)
                }
            }
        } onCancel: {
            msf_searcher_stop(searcher.handle)
        }
        try Task.checkCancellation() // an answer cut short is no answer
        guard let found else { throw EngineError.refused }
        guard let move = Move(uci: Self.text(of: found.best)) else { throw EngineError.noMove }
        let reported = withUnsafeBytes(of: found.lines) { Array($0.bindMemory(to: MSFLine.self).prefix(Int(found.count))) }
        let all = reported.map { line in
            SearchResult.Line(score: line.mate ? .mate(Int(line.score)) : .centipawns(Int(line.score)),
                              moves: Self.text(of: line.moves).split(separator: " ").compactMap { Move(uci: String($0)) })
        }
        guard let first = all.first else { throw EngineError.noMove }
        return SearchResult(best: move, score: first.score, depth: Int(found.depth), nodes: Int(found.nodes), lines: all)
    }

    /// The text in a field of the C layer.
    private static func text<Field>(of field: Field) -> String {
        withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }

    /// Time is up for one search. If it has just ended, its searcher may already be at the next one.
    private func ring(_ searcher: Searcher) {
        if !Task.isCancelled { msf_searcher_stop(searcher.handle) }
    }

    /// Ends the running searches early. Each still answers with the best move it has.
    public func stop() {
        for searcher in busy.values { msf_searcher_stop(searcher.handle) }
    }

    /// Stops what is running, refuses what is waiting, and frees the searches and the network.
    public func close() async {
        guard !closed else { return }
        closed = true
        while let waiting = queue.next() { waiting.resume(throwing: EngineError.closed) }
        stop()
        if !busy.isEmpty { await withCheckedContinuation { emptied.append($0) } }
        for searcher in idle { msf_searcher_free(searcher.handle) }
        idle = []
        if let network { msf_network_free(network) }
        network = nil
    }

    var searchesSetUp: Int { idle.count + busy.count }

    private func free(priority: SearchPriority) async throws -> Searcher {
        guard !closed, let network else { throw EngineError.closed }
        if let searcher = idle.popLast() ?? another(for: priority, network) {
            busy[ObjectIdentifier(searcher)] = searcher
            return searcher
        }
        return try await withCheckedThrowingContinuation { queue.add($0, priority: priority) }
    }

    private func another(for priority: SearchPriority, _ network: UnsafeMutableRawPointer) -> Searcher? {
        busy.count < (priority == .game ? min(most, Self.mostInAGame) : most) ? Searcher(network: network) : nil
    }

    private func release(_ searcher: Searcher) {
        if let waiting = queue.next() {
            waiting.resume(returning: searcher) // stays busy
            return
        }
        busy[ObjectIdentifier(searcher)] = nil
        idle.append(searcher)
        if busy.isEmpty {
            for waiting in emptied { waiting.resume() }
            emptied = []
        }
    }
}
