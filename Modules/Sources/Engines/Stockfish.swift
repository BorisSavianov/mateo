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

    public let best: Move
    public let score: Score
    public let depth: Int
    public let nodes: Int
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
        idle = (0..<max(1, searches)).map { _ in Searcher(network: network) }
    }

    /// Searches so many positions, or as many as fit into `limit`.
    public func search(_ position: Position, nodes: Int, within limit: Duration? = nil,
                       priority: SearchPriority = .game) async throws -> SearchResult {
        guard !position.legalMoves().isEmpty else { throw EngineError.noMove }
        return try await search(fen: position.fen, nodes: nodes, within: limit, priority: priority)
    }

    /// Below `search(_:)` so that a test can offer a position ChessCore couldn't make.
    func search(fen: String, nodes: Int, within limit: Duration? = nil, priority: SearchPriority = .game) async throws -> SearchResult {
        let searcher = try await free(priority: priority)
        let alarm = limit.map { limit in
            Task {
                try await Task.sleep(for: limit)
                ring(searcher)
            }
        }
        defer {
            alarm?.cancel()
            release(searcher)
        }
        let found: MSFResult? = await withCheckedContinuation { continuation in
            searcher.queue.async {
                var result = MSFResult()
                let taken = msf_searcher_search(searcher.handle, fen, UInt64(nodes), &result)
                continuation.resume(returning: taken ? result : nil)
            }
        }
        guard let found else { throw EngineError.refused }
        var text = found.best
        let best = withUnsafeBytes(of: &text) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        guard let move = Move(uci: best) else { throw EngineError.noMove }
        return SearchResult(best: move, score: found.mate ? .mate(Int(found.score)) : .centipawns(Int(found.score)),
                            depth: Int(found.depth), nodes: Int(found.nodes))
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

    private func free(priority: SearchPriority) async throws -> Searcher {
        if closed { throw EngineError.closed }
        if let searcher = idle.popLast() {
            busy[ObjectIdentifier(searcher)] = searcher
            return searcher
        }
        return try await withCheckedThrowingContinuation { queue.add($0, priority: priority) }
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
