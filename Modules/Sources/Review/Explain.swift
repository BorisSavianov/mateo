import ChessCore

/// The rules of data reference, section 15: mate, then material, then the pattern behind it. Where the board doesn't
/// prove a claim there is no reason, only the better line.
enum Explain {
    /// The longest mate a reason shows, in moves of the mating side.
    static let longestMate = 6

    /// `before` and `after` are the best scores of the position and of the one the move leads to, `best` the best
    /// line from the position, and `reply` the line that follows the move.
    static func slip(_ position: Position, _ move: Move, before: Score, after: Score?, best: [Move], reply: [Move])
        -> Reason? {
        let side = position.sideToMove
        let played = [move] + reply
        let opponentMates = after?.mate(by: side.opposite)
        let hadMate = before.mate(by: side)

        // A forced mate the opponent already had isn't one the move allowed.
        if let moves = opponentMates, before.mate(by: side.opposite) == nil {
            if let line = mate(from: position, played, by: side.opposite, in: moves) {
                return mateReason(.allowsMate(moves), position, line)
            }
        } else if let moves = hadMate, after?.mate(by: side) == nil,
                  let line = mate(from: position, best, by: side, in: moves) {
            return mateReason(.missesMate(moves), position, line)
        }

        guard let lost = Count(position, played), let better = Count(position, best),
              better.balance - lost.balance >= 1 else { return nil }
        if lost.balance < 0 {
            // What the move took itself, which the reply's line first has to win back.
            let took = lost.positions[1].balance(of: side) - position.balance(of: side)
            let tactic = Tactic.find(in: lost.positions[1], line: reply, behind: took)
            let material = lost.material(gainedBy: side.opposite)
            let marks = tactic.map { found in found.marks.map { $0.later(by: 1) } }
                ?? lost.captures(by: side.opposite, naming: material.taken)
            return Reason(claim: .loses(material), pattern: tactic?.pattern,
                          position: position, line: lost.line, other: better.line, marks: marks)
        }
        // With a mate against the player still to come, what could have been won isn't why the move was bad.
        guard opponentMates == nil else { return nil }
        let tactic = Tactic.find(in: position, line: best)
        let material = better.material(gainedBy: side)
        return Reason(claim: .misses(material), pattern: tactic?.pattern, position: position, line: better.line,
                      other: lost.line, marks: tactic?.marks ?? better.captures(by: side, naming: material.taken))
    }

    /// `lines` are the second pass's, best first. The move's line is held against the best of the others.
    static func good(_ position: Position, _ move: Move, lines: [ScoredLine]) -> Reason? {
        let side = position.sideToMove
        guard let index = lines.firstIndex(where: { $0.moves.first == move }) else { return nil }
        let own = lines[index]
        var rest: ScoredLine?
        // Of equally good ones, the engine's first.
        for (other, line) in lines.enumerated() where other != index {
            if rest.map({ line.score.winningChance(for: side) > $0.score.winningChance(for: side) }) ?? true {
                rest = line
            }
        }
        guard let rest else { return nil }

        // A mate that can't be shown leaves no reason: what is won on the way to it isn't why the move is good.
        if let moves = own.score.mate(by: side) {
            return mate(from: position, own.moves, by: side, in: moves)
                .map { mateReason(.forcesMate(moves), position, $0) }
        }
        if let moves = rest.score.mate(by: side.opposite) {
            return mate(from: position, rest.moves, by: side.opposite, in: moves)
                .map { mateReason(.avoidsMate(moves), position, $0) }
        }

        guard let mine = Count(position, own.moves), let theirs = Count(position, rest.moves),
              mine.balance - theirs.balance >= 1 else { return nil }
        if mine.balance > 0 {
            let tactic = Tactic.find(in: position, line: own.moves)
            let material = mine.material(gainedBy: side)
            return Reason(claim: .wins(material), pattern: tactic?.pattern, position: position, line: mine.line,
                          other: theirs.line, marks: tactic?.marks ?? mine.captures(by: side, naming: material.taken))
        }
        let material = Count.saved(by: mine, over: theirs, side: side)
        return Reason(claim: .saves(material), pattern: nil, position: position, line: theirs.line, other: mine.line,
                      marks: theirs.captures(by: side.opposite, naming: material.taken))
    }

    /// The line, if it ends in mate by `side` in exactly `moves` of its moves, six at most.
    private static func mate(from start: Position, _ line: [Move], by side: Side, in moves: Int) -> [Move]? {
        guard moves <= longestMate, line.count == 2 * moves - (start.sideToMove == side ? 1 : 0) else { return nil }
        var position = start
        for move in line {
            guard position.legalMoves().contains(move) else { return nil }
            position = position.applying(move)
        }
        return position.sideToMove != side && position.isCheck && position.legalMoves().isEmpty ? line : nil
    }

    private static func mateReason(_ claim: Reason.Claim, _ start: Position, _ line: [Move]) -> Reason {
        let last = line.count - 1
        let end = line.reduce(start) { $0.applying($1) }
        let king = end.kingSquare(of: end.sideToMove)
        // The piece that moved gives the mate, unless it only opened the line for another.
        let checkers = Sight(end).attackers(of: king, by: end.sideToMove.opposite)
        let mating = checkers.contains(line[last].to) ? line[last].to : checkers[0]
        let marks = [
            Reason.Mark(role: .mating, square: mating, piece: end.piece(on: mating)!, ply: line.count),
            Reason.Mark(role: .mated, square: king, piece: end.piece(on: king)!, ply: line.count),
        ]
        let balance = end.balance(of: start.sideToMove) - start.balance(of: start.sideToMove)
        return Reason(claim: claim, pattern: nil, position: start,
                      line: Reason.Line(moves: line, counted: line.count, balance: balance), other: nil, marks: marks)
    }
}

extension GameReview {
    /// Why each slip was bad and why each Brilliant or Strong move was good, by half-move from 1, where the board
    /// proves it. `input` is what the review was made from.
    public func reasons(for input: ReviewInput) -> [Int: Reason] {
        var reasons: [Int: Reason] = [:]
        var position = input.start
        for (index, move) in input.moves.enumerated() {
            defer { position = position.applying(move) }
            switch moves[index].label {
            case .missedWin, .blunder, .mistake, .inaccuracy:
                guard let before = input.scores[index]?.best else { continue }
                reasons[index + 1] = Explain.slip(
                    position, move, before: before, after: input.scores[index + 1]?.best, best: input.lines[index],
                    reply: input.lines[index + 1])
            case .brilliant, .strong:
                reasons[index + 1] = Explain.good(position, move, lines: input.secondPass[index + 1] ?? [])
            case .opening, .best, nil:
                continue
            }
        }
        return reasons
    }
}

extension Score {
    /// The moves in which `side` forces mate, if it does.
    func mate(by side: Side) -> Int? {
        guard case .mate(let moves) = self, (moves > 0) == (side == .white) else { return nil }
        return abs(moves)
    }
}

extension Reason.Mark {
    /// The same mark in a line that has this many moves before it.
    func later(by plies: Int) -> Reason.Mark {
        Reason.Mark(role: role, square: square, piece: piece, ply: ply + plies)
    }
}
