import ChessCore

// Every sentence a reading can say, in US English. None claims more than the board or the engine's lines show.

public struct ReadingText: Sendable, Hashable {
    /// Whether it is a moment for plans at all, or what kind the good moves are.
    public let summary: String
    /// One sentence for each fact, in the same order.
    public let points: [String]
    /// One sentence for each deed of the best line.
    public let deeds: [String]

    public init(summary: String, points: [String], deeds: [String]) {
        self.summary = summary
        self.points = points
        self.deeds = deeds
    }

    static func sentence(_ fact: Fact, in position: Position) -> String {
        let square = fact.square.name, side = fact.side.name, other = fact.side.opposite.name
        let file = String(square.prefix(1))
        switch fact.kind {
        case .idle:
            let name = position.piece(on: fact.square)?.kind.name ?? "piece"
            return Fact.Board(position).isHome(fact.square)
                ? "The \(name) on \(square) is still on its starting square." : "The \(name) on \(square) has no safe square."
        case .openFile:
            let held = Square.all.contains {
                $0.file == fact.square.file && position.piece(on: $0) == Piece(side: fact.side, kind: .rook)
            }
            return held ? "The \(file)-file is open." : "The \(file)-file is open, and \(side) has no rook on it."
        case .halfOpenFile: return "The \(file)-file is half-open for \(side)."
        case .passedPawn: return "The pawn on \(square) is passed."
        case .isolatedPawn: return "The pawn on \(square) is isolated: its side has no pawn on the files beside it."
        case .doubledPawn: return "The pawn on \(square) is doubled."
        case .outpost: return "The square \(square) is an outpost: no \(other) pawn can advance to attack it."
        case .pawnBreak: return "\(side) can break with a pawn to \(square)."
        case .space: return "\(side) has more space."
        case .bishopPair: return "\(side) has both bishops."
        case .bareKing: return "\(side)'s king has little cover, and more pieces aim at it than stand near it."
        case .homeKing: return "\(side)'s king is still on its back ranks."
        }
    }

    static func sentence(_ deed: Reading.Deed) -> String {
        switch deed {
        case .bringsOut(let kind, _): "It brings the \(kind.name) out."
        case .takesFile(let file): "It takes the \(Square(file: file, rank: 0).name.prefix(1))-file."
        case .breaks: "It breaks with a pawn."
        case .pushesPasser: "It pushes the passed pawn."
        case .gainsSpace: "It gains space."
        case .trades(let own, let theirs):
            own == theirs ? "It trades \(own.name)s." : "It trades a \(own.name) for a \(theirs.name)."
        case .kingComes: "It brings the king in."
        case .closesIn: "It aims a piece at the squares beside the king."
        }
    }
}

extension Reading {
    public var text: ReadingText {
        let summary = switch state {
        case .tactics: "Tactics come first here."
        case .opening: "Still in the opening."
        case .read: [movesSentence, playedSentence].compactMap(\.self).joined(separator: " ")
        }
        return ReadingText(summary: summary, points: facts.map { ReadingText.sentence($0, in: position) },
                           deeds: deeds.map(ReadingText.sentence))
    }

    private var movesSentence: String? {
        switch moves {
        case .pieces: goodMoves == 1 ? "The engine's best move here is a piece move." : "The engine's top moves here are piece moves."
        case .pawns: goodMoves == 1 ? "The engine's best move here is a pawn move." : "The engine's top moves here are pawn moves."
        case .either: "Pawn and piece moves both work here."
        case nil: nil
        }
    }

    private var playedSentence: String? {
        switch played {
        case .pawns: "The move played was a pawn move."
        case .pieces: "The move played was a piece move."
        case .either, nil: nil
        }
    }
}

private extension Side {
    var name: String { self == .white ? "White" : "Black" }
}
