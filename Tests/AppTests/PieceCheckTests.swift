import ChessCore
import Testing
@testable import MateoTest

@Suite struct PieceCheckTests {
    struct Combination: Hashable {
        let piece: Piece
        let dark: Bool
        init(_ question: PieceCheck.Question) { piece = question.piece; dark = question.square.isDark }
    }

    static func wrong(_ kind: PieceKind) -> PieceKind { kind == .king ? .queen : .king }

    @Test(arguments: [1, 2, 99] as [UInt64])
    func firstRoundAsksEveryKindSideAndShadeOnce(seed: UInt64) {
        var check = PieceCheck(seed: seed)
        var asked: [PieceCheck.Question] = []
        while let question = check.current {
            asked.append(question)
            check.answer(question.piece.kind)
        }
        #expect(asked.count == 24)
        #expect(Set(asked.map(Combination.init)).count == 24)
        for question in asked {
            #expect(question.position.piece(on: question.square) == question.piece)
            let pieces = Square.all.compactMap { question.position.piece(on: $0) }.count
            #expect((8...20).contains(pieces))
        }
        #expect(check.outcome == PieceCheck.Outcome(namedFirst: 24, returned: 0, namedOnReturn: 0))
        #expect(check.outcome?.passed == true)
    }

    @Test func aMissedPieceComesBackThreeTimesAmongOthers() {
        var check = PieceCheck(seed: 5)
        let missed = Combination(check.current!)
        check.answer(Self.wrong(missed.piece.kind))
        for _ in 1..<24 { check.answer(check.current!.piece.kind) }
        var later: [Combination] = []
        while let question = check.current {
            later.append(Combination(question))
            check.answer(question.piece.kind)
        }
        #expect(later.count == 6)
        #expect(later.filter { $0 == missed }.count == 3)
        #expect(zip(later, later.dropFirst()).allSatisfy { !($0 == missed && $1 == missed) })
        #expect(check.outcome == PieceCheck.Outcome(namedFirst: 23, returned: 3, namedOnReturn: 3))
        #expect(check.outcome?.passed == true)
    }

    @Test func missingItAgainFails() {
        var check = PieceCheck(seed: 5)
        let missed = Combination(check.current!)
        check.answer(Self.wrong(missed.piece.kind))
        var again = false
        while let question = check.current {
            let miss = !again && Combination(question) == missed
            if miss { again = true }
            check.answer(miss ? Self.wrong(question.piece.kind) : question.piece.kind)
        }
        #expect(check.outcome == PieceCheck.Outcome(namedFirst: 23, returned: 3, namedOnReturn: 2))
        #expect(check.outcome?.passed == false)
    }
}
