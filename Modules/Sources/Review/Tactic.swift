import ChessCore

/// The pattern behind material that changes hands (data reference, section 15, step 3). The side to move in `start`
/// is the one that wins it. Every condition is asked of the board, and a pattern that isn't certain isn't named.
struct Tactic {
    struct Found {
        let pattern: Reason.Pattern
        let marks: [Reason.Mark]
    }

    private let moves: [Move]
    /// The position before each move, and the last one.
    private let positions: [Position]
    private let winner: Side
    private var loser: Side { winner.opposite }

    /// `behind` is what the other side had won with the move before this line, which the winner must first get back.
    static func find(in start: Position, line: [Move], behind: Int = 0) -> Found? {
        var positions = [start]
        var moves: [Move] = []
        for move in line.prefix(9) {
            guard positions[moves.count].legalMoves().contains(move) else { break }
            positions.append(positions[moves.count].applying(move))
            moves.append(move)
        }
        guard !moves.isEmpty else { return nil }
        let tactic = Tactic(moves: moves, positions: positions, winner: start.sideToMove)

        // How far ahead the winner is after each move. A last capture that nothing has answered proves nothing yet.
        let ahead = positions.map { $0.balance(of: tactic.winner) - start.balance(of: tactic.winner) - behind }
        let end = moves.count > 1 && !moves.count.isMultiple(of: 2)
            ? min(ahead[moves.count], ahead[moves.count - 1]) : ahead[moves.count]
        guard end >= 1 else { return nil }

        let own = stride(from: 0, to: moves.count, by: 2)
        if let index = own.first(where: { moves[$0].promotion != nil }) { return tactic.promotion(at: index) }

        // The deciding capture: the first after which the winner stays ahead.
        guard let key = own.first(where: { index in
            positions[index].capturedSquare(by: moves[index]) != nil && ahead[(index + 1)...].allSatisfy { $0 >= 1 }
        }) else { return nil }
        return switch key {
        case 0: tactic.firstMoveTakes()
        case 2: tactic.secondMoveTakes()
        default: nil
        }
    }

    private func promotion(at index: Int) -> Found {
        let move = moves[index]
        return found(.promotion, [mark(.promoting, move.from, at: index), mark(.promoted, move.to, at: index + 1)])
    }

    private func firstMoveTakes() -> Found? {
        let start = positions[0], move = moves[0]
        // A pawn taken in passing doesn't stand where the capture lands, and none of these rows is about it.
        guard let victim = start.piece(on: move.to), let taker = start.piece(on: move.from) else { return nil }
        let taken = mark(.taken, move.to, at: 0), takes = mark(.taker, move.from, at: 0)
        // Asked once the taker has landed, so that a protector standing behind it counts.
        if Sight(positions[1]).attackers(of: move.to, by: loser).isEmpty {
            return found(.leftUnprotected, [taken, takes])
        }
        if Sight.weight(victim.kind) > Sight.weight(taker.kind) { return found(.cheaperPiece, [taken, takes]) }
        guard Exchange.gain(on: move.to, in: start) >= 1 else { return nil }
        let sight = Sight(start)
        if sight.apparentGain(on: move.to, by: winner) >= 1 { return found(.attackedMore, [taken, takes]) }
        // It looks protected, and it isn't: a protector can't leave the line to its king.
        for protector in sight.attackers(of: move.to, by: loser) {
            guard let pinner = sight.pinner(of: protector),
                  !positions[1].legalMoves().contains(where: { $0.from == protector && $0.to == move.to })
            else { continue }
            return found(.pinnedProtector,
                         [taken, mark(.protector, protector, at: 0), mark(.pinner, pinner, at: 0)])
        }
        return nil
    }

    private func secondMoveTakes() -> Found? {
        let start = positions[0], checked = positions[1]
        let first = moves[0], reply = moves[1], last = moves[2]
        let moved = first.to, taker = last.from, lost = last.to
        guard let piece = checked.piece(on: moved), let victim = positions[2].piece(on: lost),
              !(checked.isCheck && checked.legalMoves().isEmpty) else { return nil }
        let sight = Sight(checked)
        let checkers = sight.attackers(of: checked.kingSquare(of: loser), by: winner)
        // Whether the piece that falls stood on its square all along, so that the first move could be about it.
        let waited = reply.from != lost && reply.to != lost && checked.piece(on: lost) == victim

        if checkers.count > 1 {
            let both = checkers.sorted { $0 == moved && $1 != moved }
            return found(.doubleCheck, both.prefix(2).map { mark(.checker, $0, at: 1) } + [mark(.taken, lost, at: 2)])
        }

        let targets = targets(of: moved, piece)
        if taker == moved, waited, targets.count >= 2, targets.contains(lost) {
            let others = targets.filter { $0 != lost }
            return found(.fork, [mark(.forker, moved, at: 1), mark(.target, others[0], at: 1),
                                 mark(.taken, lost, at: 1)])
        }

        if let checker = checkers.first, checker != moved,
           Sight.between(checker, checked.kingSquare(of: loser))?.contains(first.from) == true {
            return found(.discoveredCheck, [mark(.opened, first.from, at: 0), mark(.checker, checker, at: 1),
                                            mark(.taken, lost, at: 2)])
        }

        let sees = waited && sight.attacks(from: taker).contains(lost)
        if taker != moved, sees, Sight.between(taker, lost)?.contains(first.from) == true {
            return found(.discoveredAttack, [mark(.opened, first.from, at: 0), mark(.slider, taker, at: 1),
                                             mark(.taken, lost, at: 1)])
        }

        // The piece in front is attacked, moves away, and only it stood between.
        if taker == moved, waited, let between = Sight.between(moved, lost), between.contains(reply.from),
           between.allSatisfy({ $0 == reply.from || checked.piece(on: $0) == nil }),
           sight.attacks(from: moved).contains(reply.from), let front = checked.piece(on: reply.from),
           Sight.weight(front.kind) >= Sight.weight(victim.kind) {
            return found(.skewer, [mark(.slider, moved, at: 1), mark(.front, reply.from, at: 1),
                                   mark(.behind, lost, at: 1)])
        }

        if waited, let protector = start.capturedSquare(by: first), start.piece(on: lost) == victim,
           Sight(start).attacks(from: protector).contains(lost) {
            return found(.protectorRemoved, [mark(.protector, protector, at: 0), mark(.taken, lost, at: 0)])
        }

        if waited, let pin = pin(on: lost, in: sight) {
            return found(.pin, [mark(.taken, lost, at: 1), mark(.pinner, pin.pinner, at: 1),
                                mark(.behind, pin.behind, at: 1)])
        }

        if reply.from != lost, let attacker = trapper(of: lost, in: sight) {
            return found(.trappedPiece, [mark(.trapped, lost, at: 1), mark(.attacker, attacker, at: 1)])
        }

        if let checker = checkers.first, sees {
            return found(.checkWinsTime, [mark(.checker, checker, at: 1), mark(.taken, lost, at: 1)])
        }

        if sees, let other = targets.first(where: { $0 != lost }) {
            return found(.twoThreats, [mark(.attacker, moved, at: 1), mark(.target, other, at: 1),
                                       mark(.taken, lost, at: 1)])
        }
        return nil
    }

    /// What the piece on `square` really threatens: the king, something worth more, or something not protected.
    /// Pawns are never targets. The most valuable comes first.
    private func targets(of square: Square, _ piece: Piece) -> [Square] {
        let position = positions[1]
        var without = Sight(position)
        without.remove(square)
        return Sight(position).attacks(from: square).filter { target in
            guard let other = position.piece(on: target), other.side == loser, other.kind != .pawn else { return false }
            return other.kind == .king || Sight.weight(other.kind) > Sight.weight(piece.kind)
                || without.attackers(of: target, by: loser).isEmpty
        }.sorted {
            (-Sight.weight(position.piece(on: $0)!.kind), $0.index)
                < (-Sight.weight(position.piece(on: $1)!.kind), $1.index)
        }
    }

    /// The bishop, rook or queen that holds the piece on `square` in front of something worth more.
    private func pin(on square: Square, in sight: Sight) -> (pinner: Square, behind: Square)? {
        guard let victim = sight[square], victim.side == loser else { return nil }
        for pinner in sight.attackers(of: square, by: winner) {
            guard let slider = sight[pinner], Sight.slides(slider.kind, along: pinner, square),
                  let behind = sight.first(beyond: square, from: pinner), let worth = sight[behind],
                  worth.side == loser, Sight.weight(worth.kind) > Sight.weight(victim.kind),
                  Sight.weight(worth.kind) > Sight.weight(slider.kind) else { continue }
            return (pinner, behind)
        }
        return nil
    }

    /// The cheapest attacker of a trapped piece: not a pawn, attacked, and losing at least two points wherever it goes.
    private func trapper(of square: Square, in sight: Sight) -> Square? {
        let position = positions[1]
        // In check, or pinned to its king, a piece stands still for another reason.
        guard let piece = position.piece(on: square), piece.side == loser, piece.kind != .pawn, !position.isCheck,
              sight.pinner(of: square) == nil else { return nil }
        let escapes = position.legalMoves().filter { $0.from == square }.contains { move in
            let gained = position.capturedSquare(by: move).flatMap { position.piece(on: $0) }?.kind.value ?? 0
            return Exchange.gain(on: move.to, in: position.applying(move)) - gained < 2
        }
        guard !escapes else { return nil }
        return sight.attackers(of: square, by: winner)
            .min { Sight.weight(sight[$0]!.kind) < Sight.weight(sight[$1]!.kind) }
    }

    private func found(_ pattern: Reason.Pattern, _ marks: [Reason.Mark]) -> Found {
        Found(pattern: pattern, marks: marks)
    }

    private func mark(_ role: Reason.Mark.Role, _ square: Square, at ply: Int) -> Reason.Mark {
        Reason.Mark(role: role, square: square, piece: positions[ply].piece(on: square)!, ply: ply)
    }
}

extension Position {
    /// The points of `side`'s pieces minus the other side's.
    func balance(of side: Side) -> Int { side == .white ? materialBalance : -materialBalance }
}
