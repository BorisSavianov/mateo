/// Which squares each piece reaches, as one bit per square.
enum Attacks {
    static let knight = table([(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)])
    static let king = table([(0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1)])
    /// Indexed by side (0 white, 1 black), then by the pawn's square.
    static let pawn = [table([(-1, 1), (1, 1)]), table([(-1, -1), (1, -1)])]

    /// Full lines from each square. The first four directions go towards higher square numbers.
    private static let rays: [[UInt64]] = [(0, 1), (1, 0), (1, 1), (-1, 1), (0, -1), (-1, 0), (-1, -1), (1, -1)].map { step in
        (0..<64).map { square in
            var bits: UInt64 = 0
            var file = square % 8 + step.0, rank = square / 8 + step.1
            while (0..<8).contains(file), (0..<8).contains(rank) {
                bits |= 1 << UInt64(rank * 8 + file)
                file += step.0
                rank += step.1
            }
            return bits
        }
    }

    static func rook(_ square: Int, _ occupied: UInt64) -> UInt64 {
        up(0, square, occupied) | up(1, square, occupied) | down(4, square, occupied) | down(5, square, occupied)
    }

    static func bishop(_ square: Int, _ occupied: UInt64) -> UInt64 {
        up(2, square, occupied) | up(3, square, occupied) | down(6, square, occupied) | down(7, square, occupied)
    }

    private static func up(_ direction: Int, _ square: Int, _ occupied: UInt64) -> UInt64 {
        let ray = rays[direction][square], blockers = ray & occupied
        return blockers == 0 ? ray : ray ^ rays[direction][blockers.trailingZeroBitCount]
    }

    private static func down(_ direction: Int, _ square: Int, _ occupied: UInt64) -> UInt64 {
        let ray = rays[direction][square], blockers = ray & occupied
        return blockers == 0 ? ray : ray ^ rays[direction][63 - blockers.leadingZeroBitCount]
    }

    private static func table(_ steps: [(Int, Int)]) -> [UInt64] {
        (0..<64).map { square in
            steps.reduce(0) { bits, step in
                let file = square % 8 + step.0, rank = square / 8 + step.1
                guard (0..<8).contains(file), (0..<8).contains(rank) else { return bits }
                return bits | 1 << UInt64(rank * 8 + file)
            }
        }
    }
}

extension UInt64 {
    /// Calls `body` with the number of every square that is set, lowest first.
    func forEachSquare(_ body: (Int) -> Void) {
        var rest = self
        while rest != 0 {
            body(rest.trailingZeroBitCount)
            rest &= rest - 1
        }
    }
}
