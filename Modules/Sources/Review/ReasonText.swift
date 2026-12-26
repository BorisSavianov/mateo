import ChessCore

// Every sentence a reason can say, in US English. None claims more than the reason's proof.

public struct ReasonText: Sendable, Hashable {
    public let summary: String
    /// One sentence for each mark, in the same order.
    public let points: [String]
}

extension Reason {
    public var text: ReasonText {
        ReasonText(summary: summary, points: marks.indices.map(point))
    }

    private var summary: String {
        switch claim {
        case .allowsMate(let moves): "Allows mate in \(moves)."
        case .missesMate(let moves): "Misses mate in \(moves)."
        case .forcesMate(let moves): "Forces mate in \(moves)."
        case .avoidsMate(let moves): "Avoids mate in \(moves)."
        case .loses(let material): "Loses \(material.words)."
        case .misses(let material): "Misses winning \(material.words)."
        case .wins(let material): "Wins \(material.words)."
        case .saves(let material): "Saves \(material.words)."
        }
    }

    private func point(_ index: Int) -> String {
        let mark = marks[index]
        let square = mark.square.name, name = mark.piece.kind.name
        let it = "the \(name) on \(square)", It = "The \(name) on \(square)"
        return switch mark.role {
        case .mating: isAboutTheOtherMove ? instead("\(it) gives mate.") : "\(It) gives mate."
        case .mated: "\(It) has no way out."
        case .promoting: "\(It) gets through."
        case .promoted: "It becomes a \(name) on \(square)."
        case .checker:
            // With two checks, the second one says so.
            index > 0 && marks[index - 1].role == .checker ? "\(It) gives check too." : "\(It) gives check."
        case .forker: "\(It) makes a fork."
        case .target:
            "It attacks \(it)."
        case .opened: "\(It) moves away and opens a line."
        case .slider:
            pattern == .skewer ? "\(It) attacks along a line." : "Now \(it) attacks."
        case .front: "\(It) stands in front and moves away."
        case .behind:
            pattern == .skewer ? "That leaves \(it) to be taken." : "\(It) stands behind it."
        case .protector:
            pattern == .protectorRemoved
                ? "\(It) protects the \(marks[1].piece.kind.name) on \(marks[1].square.name) and is taken first."
                : "\(It) is pinned and can't take back."
        case .pinner: "\(It) holds the pin."
        case .trapped: "\(It) has no safe square."
        case .attacker:
            pattern == .twoThreats ? "\(It) adds another threat." : "\(It) attacks it."
        case .taker: "\(It) can take it."
        case .taken: taken(mark, at: index, it: it, It: It)
        }
    }

    /// The piece that falls, said as its pattern needs it.
    private func taken(_ mark: Mark, at index: Int, it: String, It: String) -> String {
        switch pattern {
        case .leftUnprotected: "Nothing protects \(it)."
        case .cheaperPiece: "\(It) is worth more than what takes it."
        case .attackedMore: "\(It) isn't protected enough."
        case .pinnedProtector: "\(It) only looks protected."
        case .doubleCheck, .discoveredCheck: "Then \(it) is taken."
        case .fork: "It also attacks \(it) and takes it next."
        case .discoveredAttack, .twoThreats: "\(It) is taken next."
        case .protectorRemoved: "Then \(it) is taken."
        case .pin: "\(It) is pinned and then taken."
        case .checkWinsTime: "While the check is answered, \(it) is lost."
        case .promotion, .skewer, .trappedPiece, nil:
            capture(of: mark, at: index)
        }
    }

    private func capture(of mark: Mark, at index: Int) -> String {
        let move = line.moves[mark.ply]
        // A pawn taken in passing doesn't stand where the move ends.
        let square = move.to == mark.square ? "" : " on \(mark.square.name)"
        let sentence = "\(position(after: mark.ply).san(for: move)) takes the \(mark.piece.kind.name)\(square)."
        return index == 0 ? instead(sentence) : "Then \(sentence)"
    }

    /// Whether the marks belong to the next best move's line, which wasn't played.
    private var isAboutTheOtherMove: Bool {
        switch claim {
        case .saves, .avoidsMate: true
        default: false
        }
    }

    /// A sentence about that line says so.
    private func instead(_ sentence: String) -> String {
        isAboutTheOtherMove ? "After \(position.san(for: line.moves[0])), \(sentence)" : sentence
    }

    private func position(after plies: Int) -> Position {
        line.moves.prefix(plies).reduce(position) { $0.applying($1) }
    }
}

extension Reason.Material {
    /// Such as "a knight", "two pawns", "the exchange" or "a queen for a rook".
    var words: String {
        if taken.isEmpty { return "material" }
        if taken == [.rook], given == [.knight] || given == [.bishop] { return "the exchange" }
        return given.isEmpty ? Self.list(taken) : "\(Self.list(taken)) for \(Self.list(given))"
    }

    private static func list(_ kinds: [PieceKind]) -> String {
        var names: [String] = []
        for kind in kinds.sorted(by: >) {
            let count = kinds.count { $0 == kind }
            // Eight pawns are the most of any kind there can be.
            let words = ["", "a", "two", "three", "four", "five", "six", "seven", "eight"]
            let name = count == 1 ? "a \(kind.name)" : "\(words[min(count, 8)]) \(kind.name)s"
            if !names.contains(name) { names.append(name) }
        }
        return names.count < 2 ? names.joined() : "\(names.dropLast().joined(separator: ", ")) and \(names.last!)"
    }
}

extension PieceKind {
    var name: String { ["pawn", "knight", "bishop", "rook", "queen", "king"][rawValue] }
}
