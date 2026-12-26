/// Cuts a PGN file into its pieces. It works on bytes and passes over each one a fixed number of
/// times, so that no file, however broken, takes much longer than its size.
struct PGNScanner {
    enum Kind {
        /// The tag's name and value, and whether its closing bracket was there.
        case tag(name: Range<Int>, value: Range<Int>, closed: Bool)
        case badTag
        case comment(Range<Int>)
        case lineComment(Range<Int>)
        case unclosedComment
        case open, close
        case nag(Int)
        case word(Range<Int>)
        /// Nil for `*`.
        case result(GameResult?)
        case end
    }

    struct Token {
        var kind: Kind
        /// Where the token begins and ends in the file.
        var start: Int
        var end: Int
    }

    let bytes: [UInt8]
    var index = 0

    /// `inTags` says whether a tag may come next, which decides what a broken one means.
    mutating func next(inTags: Bool) -> Token {
        skipBlanks()
        let start = index
        let kind = read(inTags: inTags)
        return Token(kind: kind, start: start, end: index)
    }

    private mutating func read(inTags: Bool) -> Kind {
        guard index < bytes.count else { return .end }
        switch bytes[index] {
        case UInt8(ascii: "{"):
            return comment()
        case UInt8(ascii: ";"):
            let from = index + 1
            index = lineEnd(from)
            return .lineComment(from..<index)
        case UInt8(ascii: "("):
            index += 1
            return .open
        case UInt8(ascii: ")"):
            index += 1
            return .close
        case UInt8(ascii: "*"):
            index += 1
            return .result(nil)
        case UInt8(ascii: "$"):
            index += 1
            var number = 0
            while index < bytes.count, (48...57).contains(bytes[index]) {
                number = min(number * 10 + Int(bytes[index]) - 48, 1000)
                index += 1
            }
            return .nag(number)
        case UInt8(ascii: "["):
            if let tag = tag(at: index) {
                index = tag.next
                return .tag(name: tag.name, value: tag.value, closed: tag.closed)
            }
            if inTags {
                index = lineEnd(index)
                return .badTag
            }
            index += 1
            return .word(index - 1..<index)
        default:
            return word()
        }
    }

    // MARK: Blanks

    private mutating func skipBlanks() {
        while index < bytes.count {
            let byte = bytes[index]
            if byte <= 0x20 {
                index += 1
            } else if byte == UInt8(ascii: "%"), index == 0 || bytes[index - 1] == 10 || isByteOrderMark(at: index - 3) {
                index = lineEnd(index)
            } else if isByteOrderMark(at: index) {
                index += 3
            } else if isHardSpace(at: index) {
                index += 2
            } else if byte == UInt8(ascii: "}") {
                index += 1
            } else {
                return
            }
        }
    }

    private func isByteOrderMark(at i: Int) -> Bool {
        i >= 0 && i + 2 < bytes.count && bytes[i] == 0xEF && bytes[i + 1] == 0xBB && bytes[i + 2] == 0xBF
    }

    private func isHardSpace(at i: Int) -> Bool { i + 1 < bytes.count && bytes[i] == 0xC2 && bytes[i + 1] == 0xA0 }

    private func lineEnd(_ from: Int) -> Int {
        var i = from
        while i < bytes.count, bytes[i] != 10 { i += 1 }
        return i
    }

    // MARK: Words and comments

    private mutating func word() -> Kind {
        let from = index
        while index < bytes.count {
            let byte = bytes[index]
            if byte <= 0x20 || isHardSpace(at: index) { break }
            if byte == UInt8(ascii: "{") || byte == UInt8(ascii: "}") || byte == UInt8(ascii: "(") || byte == UInt8(ascii: ")")
                || byte == UInt8(ascii: ";") || byte == UInt8(ascii: "[") || byte == UInt8(ascii: "$") || byte == UInt8(ascii: "*") { break }
            index += 1
        }
        let text = bytes[from..<index]
        if text.elementsEqual("1-0".utf8) { return .result(.white) }
        if text.elementsEqual("0-1".utf8) { return .result(.black) }
        if text.elementsEqual("1/2-1/2".utf8) || text.elementsEqual("1/2".utf8) || text.elementsEqual("½-½".utf8) {
            return .result(.draw)
        }
        return .word(from..<index)
    }

    private mutating func comment() -> Kind {
        let from = index + 1
        var i = from
        while i < bytes.count {
            if bytes[i] == UInt8(ascii: "}") {
                index = i + 1
                return .comment(from..<i)
            }
            // A comment that was cut off would otherwise take the next game with it.
            if bytes[i] == UInt8(ascii: "["), followsBlankLine(i), let tag = tag(at: i), tag.closed,
               bytes[tag.next..<lineEnd(tag.next)].allSatisfy({ $0 <= 0x20 }) {
                index = i
                return .unclosedComment
            }
            i += 1
        }
        index = bytes.count
        return .unclosedComment
    }

    private func followsBlankLine(_ position: Int) -> Bool {
        var i = position - 1, newlines = 0
        while i >= 0, bytes[i] <= 0x20 {
            if bytes[i] == 10 {
                newlines += 1
                if newlines == 2 { return true }
            }
            i -= 1
        }
        return false
    }

    // MARK: Tags

    private func tag(at position: Int) -> (name: Range<Int>, value: Range<Int>, closed: Bool, next: Int)? {
        var i = position + 1
        func skipSpaces() {
            while i < bytes.count, bytes[i] == 32 || bytes[i] == 9 { i += 1 }
        }
        skipSpaces()
        let nameStart = i
        while i < bytes.count, Self.isNameByte(bytes[i]) { i += 1 }
        let name = nameStart..<i
        skipSpaces()
        guard !name.isEmpty, i < bytes.count, bytes[i] == UInt8(ascii: "\"") else { return nil }
        let from = i + 1
        i = from
        var lastQuote: Int?
        // The value ends at the first quote that a bracket follows, so that a stray quote stays part of it.
        while i < bytes.count, bytes[i] != 10 {
            if bytes[i] == UInt8(ascii: "\\"), i + 1 < bytes.count,
               bytes[i + 1] == UInt8(ascii: "\"") || bytes[i + 1] == UInt8(ascii: "\\") {
                i += 2
                continue
            }
            if bytes[i] == UInt8(ascii: "\"") {
                lastQuote = i
                var after = i + 1
                while after < bytes.count, bytes[after] == 32 || bytes[after] == 9 { after += 1 }
                if after < bytes.count, bytes[after] == UInt8(ascii: "]") {
                    return (name, from..<i, true, after + 1)
                }
            }
            i += 1
        }
        var end = lastQuote ?? i
        while end > from, bytes[end - 1] == 13 || bytes[end - 1] == UInt8(ascii: "]") { end -= 1 }
        return (name, from..<end, false, i)
    }

    static func isNameByte(_ byte: UInt8) -> Bool {
        (48...57).contains(byte) || (65...90).contains(byte) || (97...122).contains(byte) || "_+#=:-".utf8.contains(byte)
    }
}
