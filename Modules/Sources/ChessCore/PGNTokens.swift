/// A word of the movetext: a move number, a move, a mark, or several of them run together.
struct PGNWord {
    /// The part that should be a move.
    var san: ArraySlice<UInt8>?
    /// The mark at its end, such as `?!`, as a number.
    var nag: Int?
    /// Whether it says something about the game that the moves don't, such as `+-`.
    var marked = false

    private static let marks: [(String, Int)] = [("!", 1), ("?", 2), ("!!", 3), ("??", 4), ("!?", 5), ("?!", 6)]
    private static let glyphs = ["N", "TN", "D", "RR"]

    init(_ word: ArraySlice<UInt8>) {
        var rest = word
        // A move number: digits and their dots, or dots alone. `0-0` is not one.
        var after = rest.drop { (48...57).contains($0) }
        if after.isEmpty { return }
        let ellipsis = "…".utf8
        if after.first == UInt8(ascii: ".") || after.starts(with: ellipsis) {
            while true {
                if after.first == UInt8(ascii: ".") {
                    after = after.dropFirst()
                } else if after.starts(with: ellipsis) {
                    after = after.dropFirst(ellipsis.count)
                } else {
                    break
                }
            }
            rest = after
        }
        if rest.isEmpty || rest.elementsEqual("e.p.".utf8) || rest.elementsEqual("ep".utf8) || rest.elementsEqual("(ep)".utf8) { return }

        var end = rest.endIndex
        while end > rest.startIndex, rest[end - 1] == UInt8(ascii: "!") || rest[end - 1] == UInt8(ascii: "?") { end -= 1 }
        if end < rest.endIndex {
            let mark = rest[end...]
            nag = Self.marks.first { mark.elementsEqual($0.0.utf8) }?.1
            marked = true
            rest = rest[..<end]
        }
        // A glyph stuck to the move, as in `Nf3±`.
        while let last = rest.last, last >= 0x80 {
            rest = rest.dropLast()
            marked = true
        }
        if rest.isEmpty { return }

        let isNullMove = rest.elementsEqual("--".utf8)
        let hasLetterOrDigit = rest.contains { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) }
        if !isNullMove, !hasLetterOrDigit || Self.glyphs.contains(where: { rest.elementsEqual($0.utf8) }) {
            marked = true
            return
        }
        san = rest
    }
}

/// A comment's words, with the clock and score taken out of them.
struct PGNComment {
    private(set) var text: [UInt8] = []
    private(set) var clock: Int?
    private(set) var eval: PGNScore?

    /// Commands such as `[%clk 0:09:59.9]` are read if `extracting`. One that can't be read, or that
    /// the app doesn't know, stays in the text.
    init(_ bytes: ArraySlice<UInt8>, extracting: Bool) {
        // Taking one command out can complete another around it. There are two to take, so this
        // runs three times at most.
        var found = read(bytes, extracting: extracting)
        while found { found = read(text[...], extracting: extracting) }
    }

    /// One pass over the words, however many brackets there are. True if it took a command out.
    private mutating func read(_ bytes: ArraySlice<UInt8>, extracting: Bool) -> Bool {
        text = []
        text.reserveCapacity(bytes.count)
        var command: Int?
        var join = false
        var taken = false
        var previous: UInt8 = 0
        for byte in bytes {
            defer { previous = byte }
            if byte == 13 { continue }
            if join {
                if byte <= 0x20 { continue }
                if !text.isEmpty { text.append(32) }
                join = false
            }
            if byte == UInt8(ascii: "[") { closeUpBlankLines() }
            if byte == UInt8(ascii: "%"), previous == UInt8(ascii: "[") {
                command = text.count - 1
            }
            if byte == UInt8(ascii: "]"), extracting, let from = command {
                command = nil
                if take(text[(from + 2)...]) {
                    text.removeSubrange(from...)
                    trimEnd()
                    join = true
                    taken = true
                    continue
                }
            }
            text.append(byte)
        }
        trimEnd()
        let blanks = text.prefix { $0 <= 0x20 }.count
        text.removeFirst(blanks)
        return taken
    }

    /// A comment that ran to the end of its line can't keep braces when it is written in them.
    mutating func removeBraces() {
        for i in text.indices where text[i] == UInt8(ascii: "}") { text[i] = UInt8(ascii: ")") }
    }

    /// An empty line and then a tag is where a reader gives up on a comment that was never closed.
    /// So that what is kept can be written again, no comment keeps an empty line before a bracket.
    private mutating func closeUpBlankLines() {
        var end = text.count, newlines = 0
        while end > 0, text[end - 1] <= 0x20 {
            end -= 1
            if text[end] == 10 { newlines += 1 }
        }
        guard newlines > 1 else { return }
        text.removeSubrange(end...)
        text.append(10)
    }

    private mutating func trimEnd() {
        while let last = text.last, last <= 0x20 { text.removeLast() }
    }

    /// Reads `clk 0:09:59.9` or `eval -0.35`, the inside of a command.
    private mutating func take(_ body: ArraySlice<UInt8>) -> Bool {
        guard body.count <= 40 else { return false }
        let words = body.split { $0 <= 0x20 }
        guard words.count == 2 else { return false }
        if clock == nil, words[0].elementsEqual("clk".utf8), let time = Self.milliseconds(words[1]) {
            clock = time
            return true
        }
        if eval == nil, words[0].elementsEqual("eval".utf8), let score = Self.score(words[1]) {
            eval = score
            return true
        }
        return false
    }

    private static func number(_ digits: ArraySlice<UInt8>, upTo length: Int = 6) -> Int? {
        guard (1...length).contains(digits.count), digits.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return digits.reduce(0) { $0 * 10 + Int($1) - 48 }
    }

    /// The part after a decimal point as a number with `places` digits, so `5` is 500 of a thousand.
    private static func fraction(_ digits: ArraySlice<UInt8>, places: Int) -> Int? {
        guard digits.count <= places, let value = number(digits) else { return nil }
        return (digits.count..<places).reduce(value) { value, _ in value * 10 }
    }

    /// `1:02:03.4`, or with fewer parts.
    private static func milliseconds(_ text: ArraySlice<UInt8>) -> Int? {
        var parts = text.split(separator: UInt8(ascii: ":"), omittingEmptySubsequences: false)
        guard parts.count <= 3 else { return nil }
        let seconds = parts.removeLast().split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
        guard seconds.count <= 2, var total = number(seconds[0]) else { return nil }
        var unit = 60
        for part in parts.reversed() {
            guard let value = number(part) else { return nil }
            total += value * unit
            unit *= 60
        }
        var thousandths = 0
        if seconds.count == 2 {
            guard let value = fraction(seconds[1], places: 3) else { return nil }
            thousandths = value
        }
        return total * 1000 + thousandths
    }

    /// `0.35`, `-2`, or `#-3` for a mate.
    private static func score(_ text: ArraySlice<UInt8>) -> PGNScore? {
        var rest = text
        let isMate = rest.first == UInt8(ascii: "#")
        if isMate { rest = rest.dropFirst() }
        let negative = rest.first == UInt8(ascii: "-")
        if negative || rest.first == UInt8(ascii: "+") { rest = rest.dropFirst() }
        if isMate {
            return number(rest, upTo: 4).map { .mate(negative ? -$0 : $0) }
        }
        let parts = rest.split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
        guard parts.count <= 2, let pawns = number(parts[0]) else { return nil }
        var hundredths = 0
        if parts.count == 2 {
            guard let value = fraction(parts[1], places: 2) else { return nil }
            hundredths = value
        }
        let total = pawns * 100 + hundredths
        return .centipawns(negative ? -total : total)
    }
}
