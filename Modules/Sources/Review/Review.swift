import ChessCore

// Scores, labels, reasons and summaries. Milestone 7 works out what happened; milestone 8 will add why.

/// The stored figures of one game's review (data reference, section 3), as plain values.
public struct ReviewInput: Sendable, Hashable {
    public var start: Position
    /// The current line: what remains once takebacks are applied.
    public var moves: [Move]
    /// The first pass, one entry for each position, so one more than `moves`. Nil where the game is over by rule.
    public var scores: [PositionScore?]
    /// The first pass's best line from each position, empty where there is none.
    public var lines: [[Move]]
    /// Maia-3's chance of each move played, at that player's level, in thousandths.
    public var found: [Int]
    /// The second pass: by half-move from 1, lines from the position before it, best first. Empty until it has run.
    public var secondPass: [Int: [ScoredLine]]

    public init(start: Position, moves: [Move], scores: [PositionScore?], lines: [[Move]], found: [Int],
                secondPass: [Int: [ScoredLine]] = [:]) {
        self.start = start
        self.moves = moves
        self.scores = scores
        self.lines = lines
        self.found = found
        self.secondPass = secondPass
    }
}

public enum ReviewError: Error, Equatable {
    /// The scores, lines or Maia's figures don't fit the number of moves.
    case counts
    /// The move at this half-move, counted from 1, can't be played.
    case illegalMove(Int)
}

/// What a review says about one move.
public struct MoveReview: Sendable, Hashable {
    public var label: MoveLabel?
    /// The winning chance of the player who moved, with the best move and once this move was made.
    public var before, after: Double
    /// What the move gave away: nothing if it was the engine's first choice.
    public var loss: Double
}

/// Everything a review works out from its figures. None of it is stored, and the same input gives the same review.
public struct GameReview: Sendable, Hashable {
    public let moves: [MoveReview]
    /// Nil when either side has fewer than ten moves.
    public let accuracy: Accuracy?
    /// At most twelve half-moves, counted from 1, in the order of the game. They come from the first pass alone,
    /// and are the ones the second pass searches.
    public let keyMoments: [Int]
    /// Missed wins and saves of both sides.
    public let puzzles: [Puzzle]

    /// `inOpeningList` says whether a position is in the opening list.
    public init(_ input: ReviewInput, inOpeningList: (Position) -> Bool = { _ in false }) throws(ReviewError) {
        let count = input.moves.count
        guard input.scores.count == count + 1, input.lines.count == count + 1, input.found.count == count else {
            throw .counts
        }
        var positions = [input.start]
        for (index, move) in input.moves.enumerated() {
            guard positions[index].legalMoves().contains(move) else { throw .illegalMove(index + 1) }
            positions.append(positions[index].applying(move))
        }
        let chances = zip(positions, input.scores).map { position, score in
            score?.best.winningChance(for: .white) ?? Self.chanceOfAFinishedGame(position)
        }
        let figures = Self.figures(input, positions, chances, inOpeningList)

        var candidates: [MoveLabel?] = []
        var moves: [MoveReview] = []
        var puzzles: [Puzzle] = []
        for (index, move) in figures.enumerated() {
            let previous = index > 0 ? figures[index - 1] : nil
            // What the first pass says. Brilliant and Strong are only shown once the second pass agrees.
            let candidate = LabelRules.label(move, after: previous) { _ in true }
            var label = candidate
            if candidate == .brilliant || candidate == .strong {
                let lines = input.secondPass[index + 1] ?? []
                label = LabelRules.label(move, after: previous) { LabelRules.confirms($0, move, with: lines) }
            }
            candidates.append(candidate)
            moves.append(MoveReview(label: label, before: move.before, after: move.after, loss: move.loss))
            if let puzzle = Puzzle(at: index + 1, label: label, figures: move, line: input.lines[index]) {
                puzzles.append(puzzle)
            }
        }
        self.moves = moves
        self.puzzles = puzzles
        keyMoments = Self.keyMoments(labels: candidates, losses: figures.map(\.loss))
        // Ten moves for each side are twenty half-moves.
        accuracy = count / 2 >= 10
            ? Accuracy(chances: chances, losses: figures.map(\.loss), first: input.start.sideToMove) : nil
    }

    /// Every Brilliant, Strong and Missed win, then the blunders and mistakes that lose most, twelve in all. With
    /// none of these, the three largest inaccuracies. Returns half-moves counted from 1.
    static func keyMoments(labels: [MoveLabel?], losses: [Double]) -> [Int] {
        func heaviest(_ kinds: [MoveLabel?]) -> [Int] {
            labels.indices.filter { kinds.contains(labels[$0]) }.sorted { (-losses[$0], $0) < (-losses[$1], $1) }
        }
        let praised = labels.indices.filter { [.brilliant, .strong, .missedWin].contains(labels[$0]) }
        var chosen = Array((praised + heaviest([.blunder, .mistake])).prefix(12))
        if chosen.isEmpty { chosen = Array(heaviest([.inaccuracy]).prefix(3)) }
        return chosen.map { $0 + 1 }.sorted()
    }

    /// White's chance where a position has no score: a mate, or else a draw.
    private static func chanceOfAFinishedGame(_ position: Position) -> Double {
        guard position.isCheck, position.legalMoves().isEmpty else { return 50 }
        return position.sideToMove == .white ? 0 : 100
    }

    private static func figures(_ input: ReviewInput, _ positions: [Position], _ chances: [Double],
                                _ inOpeningList: (Position) -> Bool) -> [Figures] {
        var isOpening = true
        return input.moves.enumerated().map { index, move in
            let position = positions[index]
            let side = position.sideToMove
            func own(_ white: Double) -> Double { side == .white ? white : 100 - white }
            // Once a move leaves the list, no later one counts, even if it comes back to a listed position.
            isOpening = isOpening && inOpeningList(positions[index + 1])
            let isRecapture = index > 0 && input.moves[index - 1].to == move.to
                && positions[index - 1].capturedSquare(by: input.moves[index - 1]) != nil
                && position.capturedSquare(by: move) != nil
            return Figures(
                position: position, move: move, isForced: position.legalMoves().count == 1,
                before: own(chances[index]), after: own(chances[index + 1]),
                second: input.scores[index]?.second?.winningChance(for: side),
                isFirstChoice: input.lines[index].first == move, isRecapture: isRecapture,
                found: input.found[index], isOpening: isOpening)
        }
    }
}
