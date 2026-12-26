extension PGN {
    public static func write(_ games: [PGNGame]) -> String {
        games.map(\.pgn).joined(separator: "\n")
    }
}

extension PGNGame {
    /// The game as PGN text: its tags with `RecordId` added, and the moves with their variations,
    /// comments, scores and clocks. A move that isn't legal ends its line.
    public var pgn: String {
        let header = writtenTags().map { "[\($0.name) \"\(Self.quoted($0.value))\"]\n" }.joined()
        var words: [String] = []
        if let comment { words.append(Self.braced(comment)) }
        Self.write(moves, from: start ?? .start, into: &words)
        words.append(outcome?.result.pgn ?? "*")
        return header + "\n" + Self.wrapped(words)
    }

    // MARK: Tags

    private static let roster = ["Event", "Site", "Date", "Round", "White", "Black", "Result"]

    private func writtenTags() -> [PGNTag] {
        var game = self
        game.tags.removeAll { $0.name.isEmpty || !$0.name.utf8.allSatisfy(PGNScanner.isNameByte) }
        let id = recordID

        // The seven tags every program expects, in their usual order if any is missing.
        if !Self.roster.allSatisfy({ game.tag($0) != nil }) {
            let first = Self.roster.map { name in
                PGNTag(name, game.tag(name) ?? (name == "Date" ? "????.??.??" : "?"))
            }
            game.tags = first + game.tags.filter { !Self.roster.contains($0.name) }
        }
        game.set("Result", outcome?.result.pgn ?? "*")

        if let start {
            if game.tag("FEN").flatMap({ Position(pgnFEN: $0) }) != start { game.set("FEN", start.fen) }
            game.set("SetUp", "1")
        } else if let fen = game.tag("FEN"), Position(pgnFEN: fen) != .start {
            game.tags.removeAll { $0.name == "FEN" || $0.name == "SetUp" }
        }
        game.set("RecordId", id)

        // PGN has no word for most ways to end, so say it unless the file already does.
        if let outcome {
            let (final, repetitions) = finalPosition()
            let understood = Outcome.recorded(result: outcome.result, termination: game.tag("Termination"),
                                              final: final, repetitions: repetitions)
            if understood != outcome { game.set("Termination", Self.sentence(for: outcome)) }
        }
        return game.tags
    }

    private mutating func set(_ name: String, _ value: String) {
        var found = false
        for i in tags.indices where tags[i].name == name {
            tags[i].value = value
            found = true
        }
        if !found { tags.append(PGNTag(name, value)) }
    }

    /// The end of the main line, and how often that position stood on the board.
    private func finalPosition() -> (Position, Int) {
        var position = start ?? .start
        var keys = [position.key]
        for entry in moves {
            guard position.legalMoves().contains(entry.move) else { break }
            position = position.applying(entry.move)
            keys.append(position.key)
        }
        return (position, keys.reduce(0) { $0 + ($1 == position.key ? 1 : 0) })
    }

    /// A sentence as Chess.com writes it, which `Outcome.recorded` reads back.
    private static func sentence(for outcome: Outcome) -> String {
        let winner = outcome.result == .white ? "White" : "Black"
        return switch outcome.reason {
        case .checkmate: "\(winner) won by checkmate"
        case .resignation: "\(winner) won by resignation"
        case .time: "\(winner) won on time"
        case .stalemate: "Game drawn by stalemate"
        case .repetition: "Game drawn by repetition"
        case .fifty: "Game drawn by 50-move rule"
        case .material: "Game drawn by insufficient material"
        case .timeMaterial: "Game drawn by timeout vs insufficient material"
        case .agreement: "Game drawn by agreement"
        case .other: outcome.result == .draw ? "Game drawn" : "\(winner) won"
        }
    }

    private static func quoted(_ value: String) -> String {
        var text = ""
        for scalar in value.unicodeScalars {
            if scalar == "\\" || scalar == "\"" { text.append("\\") }
            text.unicodeScalars.append(scalar.value < 32 ? " " : scalar)
        }
        return text
    }

    // MARK: Moves

    private static func write(_ line: [PGNMove], from start: Position, into words: inout [String]) {
        var position = start
        var needsNumber = true
        for entry in line {
            guard position.legalMoves().contains(entry.move) else { return }
            if let before = entry.commentBefore {
                words.append(braced(before))
                needsNumber = true
            }
            let san = position.san(for: entry.move)
            if position.sideToMove == .white {
                words.append("\(position.fullmoveNumber). \(san)")
            } else {
                words.append(needsNumber ? "\(position.fullmoveNumber)... \(san)" : san)
            }
            needsNumber = false
            words += entry.nags.map { "$\($0)" }

            var said: [String] = []
            if let eval = entry.eval { said.append("[%eval \(written(eval))]") }
            if let clock = entry.clock { said.append("[%clk \(written(clock: clock))]") }
            if let comment = entry.comment { said.append(comment) }
            if !said.isEmpty {
                words.append(braced(said.joined(separator: " ")))
                needsNumber = true
            }
            for variation in entry.variations {
                var inner: [String] = []
                write(variation, from: position, into: &inner)
                guard !inner.isEmpty else { continue }
                inner[0] = "(" + inner[0]
                inner[inner.count - 1] += ")"
                words += inner
                needsNumber = true
            }
            position = position.applying(entry.move)
        }
    }

    /// A comment in braces. It can't hold a closing brace, nor an empty line before something that
    /// looks like a tag, which a reader would take for the next game.
    private static func braced(_ comment: String) -> String {
        let isBlank = { (scalar: Unicode.Scalar) in scalar.value <= 0x20 }
        var lines: [String] = []
        for scalars in comment.unicodeScalars.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" }) {
            var line = ""
            for scalar in scalars where scalar != "\r" {
                line.unicodeScalars.append(scalar == "}" ? ")" : scalar)
            }
            if line.unicodeScalars.drop(while: isBlank).first == "[" {
                while let last = lines.last, last.unicodeScalars.allSatisfy(isBlank) { lines.removeLast() }
            }
            lines.append(line)
        }
        return "{" + lines.joined(separator: "\n") + "}"
    }

    private static func written(_ eval: PGNScore) -> String {
        switch eval {
        case .mate(let moves): "#\(moves)"
        case .centipawns(let score):
            (score < 0 ? "-" : "") + "\(abs(score) / 100).\(abs(score) % 100 / 10)\(abs(score) % 10)"
        }
    }

    /// `0:09:59.9`, with as many decimals as the time needs.
    private static func written(clock: Int) -> String {
        let time = max(clock, 0)
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        var text = "\(time / 3_600_000):\(two(time / 60_000 % 60)):\(two(time / 1000 % 60))"
        var thousandths = time % 1000
        if thousandths > 0 {
            text += "."
            var unit = 100
            while thousandths > 0 {
                text += String(thousandths / unit)
                thousandths %= unit
                unit /= 10
            }
        }
        return text
    }

    /// Lines of up to 79 characters, as PGN asks, broken only between words.
    private static func wrapped(_ words: [String]) -> String {
        var text = ""
        var width = 0
        for word in words {
            let length = word.count
            if width > 0, width + 1 + length <= 79 {
                text += " "
                width += 1
            } else if width > 0 {
                text += "\n"
                width = 0
            }
            text += word
            if let newline = word.lastIndex(where: \.isNewline) {
                width = word.distance(from: newline, to: word.endIndex) - 1
            } else {
                width += length
            }
        }
        return text + "\n"
    }
}
