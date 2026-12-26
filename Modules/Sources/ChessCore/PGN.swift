import Foundation

/// PGN files, read and written as plain values. The limits are those of the data reference, section 18.
public enum PGN {
    public static let maxFileBytes = 50_000_000
    public static let maxGames = 20_000
    public static let maxGameBytes = 250_000
    public static let maxHalfMoves = 2_000
    public static let maxVariationDepth = 50

    public enum ReadError: Error, Equatable {
        case fileTooLarge
    }

    /// Reads a whole file at once. For progress, or to stop half way, use `PGNReader`.
    public static func read(_ data: Data) throws(ReadError) -> PGNFile {
        var reader = try PGNReader(data)
        var file = PGNFile()
        while let entry = reader.next() {
            switch entry {
            case .game(let game): file.games.append(game)
            case .skipped(let problem): file.skipped.append(problem)
            }
        }
        file.found = reader.found
        return file
    }
}

public struct PGNFile: Sendable, Hashable {
    public var games: [PGNGame] = []
    /// The games left out, each with the reason.
    public var skipped: [PGNProblem] = []
    /// How many games the file holds, read or not.
    public var found = 0
}

public struct PGNTag: Sendable, Hashable {
    public var name: String
    public var value: String

    public init(_ name: String, _ value: String) {
        self.name = name
        self.value = value
    }
}

/// An engine's score as `[%eval]` writes it, from White's side.
public enum PGNScore: Sendable, Hashable {
    /// Hundredths of a pawn.
    case centipawns(Int)
    /// Moves until mate. Negative if Black mates.
    case mate(Int)
}

public struct PGNMove: Sendable, Hashable {
    public var move: Move
    /// Numeric annotation glyphs. `!` is 1, `?` 2, `!!` 3, `??` 4, `!?` 5 and `?!` 6.
    public var nags: [Int]
    /// The comment before the first move of a variation.
    public var commentBefore: String?
    /// The comment after the move, without the clock and score.
    public var comment: String?
    /// Milliseconds left on the mover's clock.
    public var clock: Int?
    public var eval: PGNScore?
    /// Lines that could have been played instead of this move.
    public var variations: [[PGNMove]]

    public init(_ move: Move, nags: [Int] = [], commentBefore: String? = nil, comment: String? = nil,
                clock: Int? = nil, eval: PGNScore? = nil, variations: [[PGNMove]] = []) {
        self.move = move
        self.nags = nags
        self.commentBefore = commentBefore
        self.comment = comment
        self.clock = clock
        self.eval = eval
        self.variations = variations
    }
}

public struct PGNGame: Sendable, Hashable {
    /// All tags, in the order of the file.
    public var tags: [PGNTag]
    /// The starting position, or nil for the usual one.
    public var start: Position?
    /// The comment before the first move.
    public var comment: String?
    /// The main line, with its variations.
    public var moves: [PGNMove]
    public var outcome: Outcome?
    /// The moves as the file writes them, if they say more than the moves and clocks do.
    public var text: String?
    /// What couldn't be read in a game that was kept.
    public var problems: [PGNProblem]

    public init(tags: [PGNTag] = [], start: Position? = nil, comment: String? = nil, moves: [PGNMove] = [],
                outcome: Outcome? = nil, text: String? = nil, problems: [PGNProblem] = []) {
        self.tags = tags
        self.start = start
        self.comment = comment
        self.moves = moves
        self.outcome = outcome
        self.text = text
        self.problems = problems
    }
}

public struct PGNProblem: Sendable, Hashable {
    public enum Kind: Sendable, Hashable {
        // The game is left out. In a variation, `illegalMove` costs only the variation.
        case illegalMove, unreadable, unclosedComment, unclosedVariation, noMoves, badStart
        case variant(String), tooLong, tooManyMoves, tooDeep
        /// How many games at the end of the file were not read.
        case tooManyGames(Int)
        // The game is kept.
        case badTag, strayParenthesis
    }

    /// The game's place in the file, counted from 1.
    public var game: Int
    /// The line of the file, counted from 1.
    public var line: Int
    public var kind: Kind
    /// The move number and the move as written, for `illegalMove`.
    public var move: Int?
    public var text: String?

    public init(game: Int, line: Int, kind: Kind, move: Int? = nil, text: String? = nil) {
        self.game = game
        self.line = line
        self.kind = kind
        self.move = move
        self.text = text
    }
}
