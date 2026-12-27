import ChessCore
import Storage

/// The named openings, put together by family: "Sicilian Defense" and everything after its colon.
struct OpeningList {
    struct Family: Identifiable {
        let name: String
        /// The line the family is named after, or its shortest one.
        let main: OpeningLine
        let lines: [OpeningLine]
        var id: String { name }
    }

    let families: [Family]
    private let lines: [OpeningLine]

    /// What people play most often, for a start.
    private static let usual = ["Italian Game", "Ruy Lopez", "Sicilian Defense", "French Defense", "Caro-Kann Defense", "Scandinavian Defense",
                                "Queen's Gambit", "Queen's Pawn Game: London System", "King's Indian Defense", "English Opening"]
    let usual: [OpeningLine]

    init(_ lines: [OpeningLine]) {
        self.lines = lines
        families = Dictionary(grouping: lines) { Self.family($0.opening.name) }.map { name, lines in
            let shortest = lines.min { ($0.moves.count, $0.opening.name) < ($1.moves.count, $1.opening.name) }!
            let own = lines.filter { $0.opening.name == name }.min { $0.moves.count < $1.moves.count }
            return Family(name: name, main: own ?? shortest, lines: lines)
        }.sorted { $0.name < $1.name }
        usual = Self.usual.compactMap { name in lines.filter { $0.opening.name == name }.min { $0.moves.count < $1.moves.count } }
    }

    static func family(_ name: String) -> String { String(name.prefix { $0 != ":" }) }

    /// Every line whose name has all the words, or whose code is this one. Names that begin with the first
    /// word come before the others, and short lines before long ones.
    func search(_ text: String) -> [OpeningLine] {
        let words = text.split(separator: " ").map(Self.plain)
        guard !words.isEmpty else { return [] }
        return lines.compactMap { line -> (order: (Int, Int, String), line: OpeningLine)? in
            let name = Self.plain(line.opening.name), code = line.opening.code.lowercased()
            guard words.allSatisfy({ name.contains($0) || code == $0 }) else { return nil }
            return ((name.hasPrefix(words[0]) ? 0 : 1, line.moves.count, name), line)
        }.sorted { $0.order < $1.order }.map(\.line)
    }

    /// "Grünfeld" is found as "grunfeld", and "Queen’s" with either apostrophe.
    private static func plain(_ text: some StringProtocol) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).replacing("’", with: "'")
    }

    func name(of moves: [Move]) -> String? { lines.first { $0.moves == moves }?.opening.name }

    /// `1 e4 e5 2 Nf3`
    static func text(_ moves: [Move]) -> String {
        var position = Position.start, words: [String] = []
        for (index, move) in moves.enumerated() {
            if index.isMultiple(of: 2) { words.append("\(index / 2 + 1)") }
            words.append(position.san(for: move))
            position = position.applying(move)
        }
        return words.joined(separator: " ")
    }
}
