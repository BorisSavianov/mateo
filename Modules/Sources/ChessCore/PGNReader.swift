import Foundation

public enum PGNEntry: Sendable, Hashable {
    case game(PGNGame)
    case skipped(PGNProblem)
}

/// Reads a PGN file one game at a time. A broken game is reported and the rest is still read.
public struct PGNReader {
    private var scanner: PGNScanner
    /// Line numbers are counted up to here.
    private var counted = (offset: 0, line: 1)
    private var finished = false
    /// The number of games seen so far.
    public private(set) var found = 0

    public init(_ data: Data) throws(PGN.ReadError) {
        guard data.count <= PGN.maxFileBytes else { throw .fileTooLarge }
        scanner = PGNScanner(bytes: [UInt8](data))
    }

    /// How much of the file has been read, from 0 to 1.
    public var progress: Double {
        finished ? 1 : Double(scanner.index) / Double(max(scanner.bytes.count, 1))
    }

    public mutating func next() -> PGNEntry? {
        guard !finished else { return nil }
        guard let raw = collect() else {
            finished = true
            return nil
        }
        found += 1
        if found > PGN.maxGames {
            let line = line(at: raw.start)
            var more = 1
            while collect() != nil { more += 1 }
            found += more - 1
            finished = true
            return .skipped(PGNProblem(game: PGN.maxGames + 1, line: line, kind: .tooManyGames(more)))
        }
        return parse(raw)
    }

    /// The moves of a text without tags, from a known position.
    mutating func movesAlone(from start: Position) -> PGNGame? {
        guard let raw = collect() else { return nil }
        found += 1
        guard case .game(let game) = parse(raw, from: start) else { return nil }
        return game
    }

    // MARK: Where one game ends and the next begins

    private struct RawGame {
        var tags: [PGNScanner.Token] = []
        var moves: [PGNScanner.Token] = []
        var badTags: [Int] = []
        var start = 0
        var end = 0
        var tooLong = false
    }

    private mutating func collect() -> RawGame? {
        var game = RawGame()
        var start: Int?
        var names: Set<String> = []
        var inTags = true, ended = false, blankLine = false
        var depth = 0

        loop: while true {
            let mark = scanner.index
            let token = scanner.next(inTags: inTags)
            if inTags, !names.isEmpty, newlines(mark..<token.start) > 1 { blankLine = true }
            switch token.kind {
            case .end:
                break loop
            case .tag(let name, _, _):
                let name = String(decoding: scanner.bytes[name], as: UTF8.self)
                // A second Event, or any tag again after a blank line, begins a new game.
                if !inTags || (names.contains(name) && (name == "Event" || blankLine)) {
                    scanner.index = mark
                    break loop
                }
                // Comments ahead of the tags belong to the file, not to the game.
                if names.isEmpty {
                    game.moves.removeAll()
                    game.tooLong = false
                }
                names.insert(name)
                if start == nil || game.tags.isEmpty { start = token.start }
                if !game.tooLong { game.tags.append(token) }
            case .badTag:
                if start == nil { start = token.start }
                if game.badTags.count < 10 { game.badTags.append(token.start) }
            case .comment, .lineComment, .unclosedComment:
                // After the result, a comment set apart by an empty line is not about this game.
                if ended, newlines(mark..<token.start) > 1 {
                    scanner.index = mark
                    break loop
                }
                if start == nil { start = token.start }
                if !game.tooLong { game.moves.append(token) }
            default:
                if ended {
                    if case .result = token.kind {} else if case .close = token.kind {} else {
                        scanner.index = mark
                        break loop
                    }
                }
                inTags = false
                if start == nil { start = token.start }
                switch token.kind {
                case .open: depth += 1
                case .close: depth -= 1
                case .result where depth <= 0: ended = true
                default: break
                }
                if !game.tooLong { game.moves.append(token) }
            }
            game.end = token.end
            if let start, game.end - start > PGN.maxGameBytes { game.tooLong = true }
        }

        // Comments alone are not a game.
        let hasMoveText = game.moves.contains { token in
            switch token.kind {
            case .comment, .lineComment: false
            default: true
            }
        }
        guard let start, hasMoveText || !game.tags.isEmpty || !game.badTags.isEmpty else { return nil }
        game.start = start
        return game
    }

    private func newlines(_ range: Range<Int>) -> Int {
        scanner.bytes[range].reduce(0) { $0 + ($1 == 10 ? 1 : 0) }
    }

    private mutating func line(at offset: Int) -> Int {
        if offset < counted.offset { counted = (0, 1) }
        counted.line += newlines(counted.offset..<offset)
        counted.offset = offset
        return counted.line
    }

    // MARK: One game

    private mutating func parse(_ raw: RawGame, from given: Position? = nil) -> PGNEntry {
        let number = found
        let firstLine = line(at: raw.start)
        func skip(_ kind: PGNProblem.Kind) -> PGNEntry { .skipped(PGNProblem(game: number, line: firstLine, kind: kind)) }
        guard !raw.tooLong else { return skip(.tooLong) }

        let text = PGNText(bytes: scanner.bytes, game: raw.start..<raw.end)
        var tags: [PGNTag] = []
        tags.reserveCapacity(raw.tags.count)
        var problems: [PGNProblem] = []
        for token in raw.tags {
            guard case .tag(let name, let value, _) = token.kind else { continue }
            tags.append(PGNTag(text.decode(name), text.tagValue(value)))
        }
        for offset in raw.badTags {
            problems.append(PGNProblem(game: number, line: line(at: offset), kind: .badTag))
        }
        var game = PGNGame(tags: tags)

        if let variant = game.tag("Variant"), !["", "standard", "chess", "from position"].contains(variant.lowercased()) {
            return skip(.variant(String(variant.prefix(40))))
        }
        var position = given ?? .start
        if given == nil, let fen = game.tag("FEN"), !fen.isEmpty {
            guard let read = Position(pgnFEN: fen) else { return skip(.badStart) }
            position = read
        }
        if position != .start { game.start = position }

        var lines = PGNLines(start: position)
        var marked = false, sawVariation = false, sawComment = false
        var result: GameResult?
        var fatal: PGNProblem?
        var depth = 0

        func problem(_ kind: PGNProblem.Kind, at offset: Int, move: Int? = nil, text: String? = nil) -> PGNProblem {
            PGNProblem(game: number, line: line(at: offset), kind: kind, move: move, text: text)
        }

        moves: for token in raw.moves {
            switch token.kind {
            case .comment(let range), .lineComment(let range):
                var comment = PGNComment(scanner.bytes[range], extracting: lines.takesCommands)
                if case .lineComment = token.kind { comment.removeBraces() }
                let words = text.decode(comment.text)
                if !words.isEmpty || comment.eval != nil { sawComment = true }
                lines.add(words.isEmpty ? nil : words, clock: comment.clock, eval: comment.eval)
            case .unclosedComment:
                fatal = problem(.unclosedComment, at: token.start)
                break moves
            case .open:
                sawVariation = true
                depth += 1
                if depth > PGN.maxVariationDepth {
                    fatal = problem(.tooDeep, at: token.start)
                    break moves
                }
                lines.open()
            case .close:
                if depth == 0 {
                    if problems.count < 10 { problems.append(problem(.strayParenthesis, at: token.start)) }
                } else {
                    depth -= 1
                    lines.close()
                }
            case .nag(let nag):
                marked = true
                if nag <= 255 { lines.add(nag: nag) }
            case .result(let marker):
                if depth == 0, result == nil { result = marker }
            case .word(let range):
                let word = PGNWord(scanner.bytes[range])
                if word.marked { marked = true }
                if let san = word.san {
                    guard lines.isReading else { continue }
                    let moveNumber = lines.moveNumber
                    if !lines.play(san: text.decode(san)) {
                        let written = String(text.decode(range).prefix(12))
                        let found = problem(.illegalMove, at: token.start, move: moveNumber, text: written)
                        if lines.isMainLine {
                            fatal = found
                            if game.tags.isEmpty, lines.mainLine.isEmpty { fatal = problem(.unreadable, at: token.start) }
                            break moves
                        }
                        if problems.count < 10 { problems.append(found) }
                        lines.giveUp()
                    } else if lines.isMainLine, lines.mainLine.count > PGN.maxHalfMoves {
                        fatal = problem(.tooManyMoves, at: token.start)
                        break moves
                    }
                }
                if let nag = word.nag { lines.add(nag: nag) }
            case .tag, .badTag, .end:
                break
            }
        }

        if let fatal { return .skipped(fatal) }
        if depth > 0 { return skip(.unclosedVariation) }
        let mainLine = lines.mainLine
        guard !mainLine.isEmpty else { return skip(.noMoves) }

        game.moves = mainLine
        game.comment = lines.comment
        game.problems = problems
        let written: GameResult? = switch game.tag("Result") {
        case "1-0": .white
        case "0-1": .black
        case "1/2-1/2", "1/2": .draw
        default: result
        }
        game.outcome = Outcome.recorded(result: written, termination: game.tag("Termination"),
                                        final: lines.final, repetitions: lines.repetitions)
        if sawVariation || sawComment || marked, let first = raw.moves.first {
            game.text = text.decode(first.start..<raw.moves[raw.moves.count - 1].end)
        }
        return .game(game)
    }
}

extension PGN {
    /// Reads the moves of a game again from the text kept with it, or nil if there are none.
    public static func moves(in text: String, from start: Position) -> PGNGame? {
        guard var reader = try? PGNReader(Data(text.utf8)) else { return nil }
        return reader.movesAlone(from: start)
    }
}

/// How the bytes of one game become text: UTF-8 if all of it is, and otherwise Latin-1.
private struct PGNText {
    let bytes: [UInt8]
    let isUTF8: Bool

    init(bytes: [UInt8], game: Range<Int>) {
        self.bytes = bytes
        isUTF8 = String(validating: bytes[game], as: UTF8.self) != nil
    }

    func decode(_ range: Range<Int>) -> String { decode(bytes[range]) }

    func decode(_ slice: some Collection<UInt8>) -> String {
        if isUTF8 { return String(decoding: slice, as: UTF8.self) }
        return String(String.UnicodeScalarView(slice.map { UnicodeScalar($0) }))
    }

    /// A tag's value with `\"` and `\\` undone.
    func tagValue(_ range: Range<Int>) -> String {
        guard bytes[range].contains(UInt8(ascii: "\\")) else { return decode(range) }
        var value: [UInt8] = []
        var i = range.lowerBound
        while i < range.upperBound {
            if bytes[i] == UInt8(ascii: "\\"), i + 1 < range.upperBound,
               bytes[i + 1] == UInt8(ascii: "\"") || bytes[i + 1] == UInt8(ascii: "\\") {
                i += 1
            }
            value.append(bytes[i])
            i += 1
        }
        return decode(value)
    }
}

/// The lines being read: the main line and, inside it, the variations that are open.
private struct PGNLines {
    private struct Line {
        var position: Position
        /// The position before the last move, where a variation starts.
        var previous: Position?
        var moves: [PGNMove] = []
        var before: String?
    }

    private var lines: [Line]
    /// Parentheses inside a part that isn't being read.
    private var ignored = 0
    private var givenUp = false
    private var keys: [Position.RepetitionKey]
    private(set) var comment: String?

    init(start: Position) {
        lines = [Line(position: start)]
        keys = [start.key]
    }

    var isReading: Bool { ignored == 0 && !givenUp }
    var isMainLine: Bool { lines.count == 1 }
    var mainLine: [PGNMove] { lines[0].moves }
    var moveNumber: Int { lines[lines.count - 1].position.fullmoveNumber }
    var final: Position { lines[0].position }
    var repetitions: Int { keys.reduce(0) { $0 + ($1 == final.key ? 1 : 0) } }
    /// A clock or score belongs to a move, so before the first one it stays in the comment.
    var takesCommands: Bool { !isReading || !lines[lines.count - 1].moves.isEmpty }

    mutating func play(san: String) -> Bool {
        let top = lines.count - 1
        guard let move = lines[top].position.move(san: san) else { return false }
        lines[top].previous = lines[top].position
        lines[top].position = lines[top].position.applying(move)
        lines[top].moves.append(PGNMove(move, commentBefore: lines[top].before))
        lines[top].before = nil
        if top == 0 { keys.append(lines[0].position.key) }
        return true
    }

    /// Stops reading the open variation, because one of its moves couldn't be read.
    mutating func giveUp() { givenUp = true }

    mutating func open() {
        guard isReading, let previous = lines[lines.count - 1].previous else {
            ignored += 1
            return
        }
        lines.append(Line(position: previous))
    }

    mutating func close() {
        if ignored > 0 {
            ignored -= 1
            return
        }
        guard lines.count > 1 else { return }
        let line = lines.removeLast()
        givenUp = false
        guard !line.moves.isEmpty else { return }
        let top = lines.count - 1
        lines[top].moves[lines[top].moves.count - 1].variations.append(line.moves)
    }

    mutating func add(nag: Int) {
        let top = lines.count - 1
        guard isReading, !lines[top].moves.isEmpty else { return }
        lines[top].moves[lines[top].moves.count - 1].nags.append(nag)
    }

    mutating func add(_ words: String?, clock: Int?, eval: PGNScore?) {
        guard isReading else { return }
        let top = lines.count - 1
        guard !lines[top].moves.isEmpty else {
            if let words {
                if top == 0 { Self.join(&comment, words) } else { Self.join(&lines[top].before, words) }
            }
            return
        }
        let last = lines[top].moves.count - 1
        if let words { Self.join(&lines[top].moves[last].comment, words) }
        if let clock { lines[top].moves[last].clock = clock }
        if let eval { lines[top].moves[last].eval = eval }
    }

    private static func join(_ comment: inout String?, _ more: String) {
        if comment == nil {
            comment = more
        } else {
            comment!.append("\n")
            comment!.append(more)
        }
    }
}

extension PGNGame {
    /// The value of the last tag with this name.
    public func tag(_ name: String) -> String? { tags.last { $0.name == name }?.value }
}
