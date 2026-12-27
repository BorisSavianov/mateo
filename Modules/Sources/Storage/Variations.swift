import ChessCore
import CryptoKit
import Foundation

/// The lines beside a game's own: those its file brought, and those you added (data reference, section 3, Notes).
public struct Variations: Sendable, Equatable {
    private struct Step: Sendable, Equatable {
        var move: Move
        var from: String
        var order: Int
        var stamp: Stamp
        var isOff = false
    }

    /// By the place each one leads to.
    private var steps: [String: Step] = [:]
    /// The moves that branch off at a place, in order. Only those that are shown.
    private var branches: [String: [Move]] = [:]

    /// A position's name: the start of the fingerprint of the moves that lead there.
    static func place(after moves: some Sequence<Move>) -> String {
        let text = moves.map(\.uci).joined(separator: " ")
        return text.isEmpty ? "0" : String(SHA256.hash(data: Data(text.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined())
    }

    public init(_ record: GameRecord) {
        guard let replay = GameReplay(record) else { return }
        if let written = record.json["pgn"]?["text"]?.string.flatMap({ PGN.moves(in: $0, from: replay.start) }) {
            add(written.moves, after: [])
        }
        if case .object(let notes)? = record.json["notes"] {
            for (key, note) in notes where key.hasPrefix("l:") {
                guard let pair = note.array, pair.count == 2, let move = pair[0]["m"]?.string.flatMap({ Move(uci: $0) }),
                      let from = pair[0]["from"]?.string else { continue }
                steps[String(key.dropFirst(2))] = Step(move: move, from: from, order: pair[0]["n"]?.int ?? 1, stamp: Stamp(pair[1]) ?? .never,
                                                       isOff: pair[0]["off"]?.bool == true)
            }
        }
        // A removed move is shown again while a living one follows it.
        for (_, step) in steps where !step.isOff {
            var place = step.from
            for _ in 0..<steps.count {
                guard steps[place]?.isOff == true else { break }
                steps[place]?.isOff = false
                place = steps[place]!.from
            }
        }
        show(beside: replay.moves, from: replay.start)
    }

    /// Lines that aren't in a record yet, such as those of the analysis board. Each starts at the first move.
    public init(lines: [[Move]], beside own: [Move], start: Position) {
        for line in lines { _ = adding(line, own: own) }
        show(beside: own, from: start)
    }

    /// Finds the branches among the steps, and leaves out what can't be reached or played.
    private mutating func show(beside main: [Move], from start: Position) {
        var own: Set<String> = []
        for count in 1...max(main.count, 1) { own.insert(Self.place(after: main.prefix(count))) }
        let shown = steps.filter { !$0.value.isOff && !own.contains($0.key) }.values
        for (from, moves) in Dictionary(grouping: shown, by: \.from) {
            branches[from] = moves.sorted { ($0.order, $0.stamp, $0.move.uci) < ($1.order, $1.stamp, $1.move.uci) }.map(\.move)
        }
        // What can't be reached from the game, or isn't legal there, is damage. It stays in the record and isn't shown.
        var reached: [String: [Move]] = [:]
        func walk(_ position: Position, _ moves: [Move]) {
            let place = Self.place(after: moves)
            guard let next = branches[place] else { return }
            let legal = next.filter(position.legalMoves().contains)
            if !legal.isEmpty { reached[place] = legal }
            for move in legal { walk(position.applying(move), moves + [move]) }
        }
        var position = start
        for count in 0...main.count {
            walk(position, Array(main.prefix(count)))
            if count < main.count { position = position.applying(main[count]) }
        }
        branches = reached
    }

    public var isEmpty: Bool { branches.isEmpty }

    /// The moves that branch off after these, besides the game's own next move.
    public func moves(after line: some Sequence<Move>) -> [Move] { branches[Self.place(after: line)] ?? [] }

    /// Reads a file's main line and the variations inside it.
    private mutating func add(_ line: [PGNMove], after before: [Move], isVariation: Bool = false) {
        var path = before
        for entry in line {
            let from = Self.place(after: path)
            if isVariation { insert(entry.move, from: from, path) }
            for variation in entry.variations { add(variation, after: path, isVariation: true) }
            path.append(entry.move)
        }
    }

    private mutating func insert(_ move: Move, from: String, _ path: [Move]) {
        let place = Self.place(after: path + [move])
        guard steps[place] == nil else { return }
        steps[place] = Step(move: move, from: from, order: nextOrder(from), stamp: .never)
    }

    private func nextOrder(_ from: String) -> Int { (steps.values.filter { $0.from == from }.map(\.order).max() ?? 0) + 1 }

    // MARK: Changes, as entries of the notes

    /// The notes of a new game that brings these lines with it.
    static func notes(of lines: [[Move]], beside own: [Move]) -> JSON {
        var tree = Variations(lines: [], beside: own, start: .start), notes: [String: JSON] = [:]
        for line in lines { notes.merge(tree.adding(line, own: own).mapValues { .array([$0, Stamp.never.json]) }) { $1 } }
        return .object(notes)
    }

    /// What to write so that `line`, from the start of the game, is there. `own` are the game's moves.
    fileprivate mutating func adding(_ line: [Move], own: [Move]) -> [String: JSON] {
        var notes: [String: JSON] = [:]
        for count in line.indices {
            let place = Self.place(after: line.prefix(count + 1)), from = Self.place(after: line.prefix(count))
            if count < own.count, line.prefix(count + 1).elementsEqual(own.prefix(count + 1)) { continue }
            if let step = steps[place], !step.isOff { continue }
            let order = steps[place]?.order ?? nextOrder(from)
            steps[place] = Step(move: line[count], from: from, order: order, stamp: .never)
            notes["l:" + place] = Self.json(line[count], from, order)
        }
        return notes
    }

    /// What to write so that the last move of `line`, and everything after it, is gone.
    fileprivate func removing(_ line: [Move]) -> [String: JSON] {
        var notes: [String: JSON] = [:], places = [Self.place(after: line)]
        while let place = places.popLast() {
            guard let step = steps[place], notes["l:" + place] == nil else { continue }
            guard case .object(var entry) = Self.json(step.move, step.from, step.order) else { continue }
            entry["off"] = .bool(true)
            notes["l:" + place] = .object(entry)
            places += steps.filter { $0.value.from == place }.keys
        }
        return notes
    }

    private static func json(_ move: Move, _ from: String, _ order: Int) -> JSON {
        .object(["m": .string(move.uci), "from": .string(from), "n": .int(order)])
    }

    // MARK: Writing

    /// The lines that replace the move after `path`, as a PGN file holds them.
    func written(after path: [Move]) -> [[PGNMove]] { moves(after: path).map { line(from: $0, path) } }

    private func line(from first: Move, _ path: [Move]) -> [PGNMove] {
        var line = [PGNMove(first)], path = path + [first]
        while true {
            let next = moves(after: path)
            guard let move = next.first else { return line }
            line.append(PGNMove(move, variations: next.dropFirst().map { self.line(from: $0, path) }))
            path.append(move)
        }
    }
}

extension GameDatabase {
    /// Keeps a line beside a game. `line` starts at the game's first move; what the game or another line already has
    /// isn't written again.
    public func addVariation(_ id: String, _ line: [Move]) async throws {
        try await changeNotes(id) { record, own in
            var tree = Variations(record)
            return tree.adding(line, own: own)
        }
    }

    /// Removes the last move of `line` with everything that follows it there.
    public func removeVariation(_ id: String, _ line: [Move]) async throws {
        try await changeNotes(id) { record, _ in Variations(record).removing(line) }
    }

    private func changeNotes(_ id: String, _ body: @escaping @Sendable (GameRecord, [Move]) -> [String: JSON]) async throws {
        try await write { db, stamp in
            guard var record = try Self.game(id, db), !record.isEmptied, let replay = GameReplay(record) else { return }
            let new = body(record, replay.moves)
            guard !new.isEmpty else { return }
            var notes: [String: JSON] = [:]
            if case .object(let kept)? = record.json["notes"] { notes = kept }
            for (key, value) in new { notes[key] = .array([value, stamp.json]) }
            record.set("notes", .object(notes))
            // iCloud takes no larger record.
            guard record.json.data.count <= GameDatabase.recordLimit else { throw DatabaseProblem.other("This game can't hold more lines.") }
            try self.store("game-" + id, record.json, unsent: true, db)
        }
    }
}
