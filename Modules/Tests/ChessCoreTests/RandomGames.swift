import ChessCore
import Foundation

/// Random numbers that are the same on every run.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Games of random legal moves, with everything a PGN file can say about them.
struct RandomGames {
    var random: SplitMix

    init(seed: UInt64) { random = SplitMix(state: seed) }

    private static let words = ["good", "bad?", "why \"not\"", "Ünïcode ♞", "[%cal Ge2e4]", "1-0", "( )", "; %", "a\nsecond line"]

    private mutating func chance(_ percent: Int) -> Bool { Int.random(in: 0..<100, using: &random) < percent }

    private mutating func comment() -> String? {
        chance(8) ? Self.words.randomElement(using: &random) : nil
    }

    /// Up to `length` moves from `position`, with variations `depth` levels deep.
    mutating func line(from position: Position, length: Int, depth: Int, annotated: Bool) -> [PGNMove] {
        var position = position
        var line: [PGNMove] = []
        for _ in 0..<length {
            let legal = position.legalMoves()
            guard let move = legal.randomElement(using: &random), !position.isDeadByMaterial else { break }
            var entry = PGNMove(move, clock: Int.random(in: 0...6000, using: &random) * 100)
            if annotated {
                if chance(8) { entry.nags = [Int.random(in: 1...19, using: &random)] }
                entry.comment = comment()
                if chance(15) { entry.eval = chance(10) ? .mate(Int.random(in: -9...9, using: &random)) : .centipawns(Int.random(in: -999...999, using: &random)) }
                if depth > 0, chance(6) {
                    var other = self.line(from: position, length: Int.random(in: 1...6, using: &random), depth: depth - 1, annotated: true)
                    if !other.isEmpty {
                        if chance(30) { other[0].commentBefore = "instead" }
                        entry.variations = [other]
                    }
                }
            }
            line.append(entry)
            position = position.applying(move)
        }
        return line
    }

    mutating func game(length: Int = 80, annotated: Bool = true) -> PGNGame {
        var moves: [PGNMove] = []
        while moves.isEmpty { moves = line(from: .start, length: length, depth: 3, annotated: annotated) }
        var game = PGNGame(tags: [
            PGNTag("Event", "Random"), PGNTag("Site", "?"), PGNTag("Date", "2026.11.0\(Int.random(in: 1...9, using: &random))"),
            PGNTag("Round", "-"), PGNTag("White", "Player\(Int.random(in: 0...99, using: &random))"), PGNTag("Black", "Other"),
            PGNTag("Result", "*"), PGNTag("TimeControl", "600+5"),
        ], moves: moves)
        if annotated { game.comment = comment() }
        var replay = Game()
        for entry in moves where replay.outcome == nil { try! replay.play(entry.move) }
        // Only a game the rules haven't ended can end some other way.
        game.outcome = replay.outcome ?? [Outcome(.white, .resignation), Outcome(.black, .time), Outcome(.draw, .agreement),
                                          Outcome(.white, .other), nil].randomElement(using: &random)!
        if replay.outcome != nil, replay.moves.count < moves.count { game.moves = Array(moves.prefix(replay.moves.count)) }
        return game
    }
}
