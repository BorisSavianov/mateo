import ChessCore
import Observation
import Storage

/// Where you are in a reviewed game or on the analysis board: a place in the game itself, and any moves of your own from there.
@MainActor
@Observable
final class LineWalk {
    let start: Position
    /// The game's moves.
    let moves: [Move]
    private(set) var variations: Variations
    /// Half-moves of the game before you leave it.
    private(set) var place = 0
    /// Your moves from there.
    private(set) var branch: [Move] = []
    /// A line you made or removed, to be saved.
    @ObservationIgnored var onChange: ((Change) -> Void)?

    enum Change: Equatable { case added([Move]), removed([Move]) }

    init(start: Position, moves: [Move], variations: Variations) {
        self.start = start
        self.moves = moves
        self.variations = variations
    }

    /// Every move from the start to what the board shows.
    var path: [Move] { moves.prefix(place) + branch }
    var isInBranch: Bool { !branch.isEmpty }
    var position: Position { path.reduce(start) { $0.applying($1) } }

    /// The last move is in it, so that the board can show it.
    var game: Game {
        guard let last = path.last else { return Game(start: start) }
        var game = Game(start: path.dropLast().reduce(start) { $0.applying($1) })
        try? game.play(last)
        return game
    }

    func update(_ new: Variations) { variations = new }

    /// Goes to a place in the game.
    func go(to new: Int) {
        branch = []
        place = min(max(new, 0), moves.count)
    }

    /// Goes to the end of any line from the start.
    func go(along path: [Move]) {
        let same = zip(path, moves).prefix { $0 == $1 }.count
        place = same
        branch = Array(path.dropFirst(same))
    }

    var canStepBack: Bool { place > 0 || isInBranch }
    var canStepOn: Bool { next != nil }

    /// The move that follows here: the game's own, or the first of yours.
    private var next: Move? {
        if !isInBranch, place < moves.count { return moves[place] }
        return variations.moves(after: path).first
    }

    /// The line that is open: what the board shows, and what follows it.
    var line: [Move] {
        if !isInBranch { return moves }
        var line = path
        while let next = variations.moves(after: line).first { line.append(next) }
        return line
    }

    func step(_ direction: Int) {
        if direction < 0 {
            if isInBranch { branch.removeLast() } else { place = max(0, place - 1) }
        } else if let next {
            go(along: path + [next])
        }
    }

    /// A move you made on the board. One the game or a line already has only goes there.
    func play(_ move: Move) {
        guard position.legalMoves().contains(move) else { return }
        let known = !isInBranch && place < moves.count && moves[place] == move || variations.moves(after: path).contains(move)
        go(along: path + [move])
        if !known { onChange?(.added(path)) }
    }

    /// Takes away the move at the end of `path` and what follows it.
    func remove(_ path: [Move]) {
        if self.path.starts(with: path) { go(along: Array(path.dropLast())) }
        onChange?(.removed(path))
    }

    /// One line under the game's move: moves that follow each other. A line that branches off inside it comes right
    /// after it, one step further in.
    struct Row: Identifiable, Equatable {
        /// The moves from the start of the game to before the first of `moves`.
        let before: [Move]
        let moves: [Move]
        let depth: Int
        var id: [Move] { before + [moves[0]] }
    }

    /// The lines that leave the game at a place, instead of the move after it.
    func rows(at place: Int) -> [Row] { rows(after: Array(moves.prefix(place)), depth: 0, skippingFirst: false) }

    private func rows(after path: [Move], depth: Int, skippingFirst: Bool) -> [Row] {
        // Nobody reads lines within lines within lines, and a damaged file could nest them without end.
        guard depth < 6 else { return [] }
        var rows: [Row] = []
        for first in variations.moves(after: path).dropFirst(skippingFirst ? 1 : 0) {
            var line = [first]
            while let next = variations.moves(after: path + line).first { line.append(next) }
            rows.append(Row(before: path, moves: line, depth: depth))
            for count in 1..<max(line.count, 1) { rows += self.rows(after: path + line.prefix(count), depth: depth + 1, skippingFirst: true) }
        }
        return rows
    }
}
