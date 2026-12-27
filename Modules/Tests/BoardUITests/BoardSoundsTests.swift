@testable import BoardUI
import Foundation
import Testing

@Suite struct BoardSoundsTests {
    static func sounds(_ names: [String]) -> BoardSounds { BoardSounds(files: names.map { URL(filePath: "/nowhere/\($0).wav") }) }

    @Test func neverTheSameVariationTwiceInARow() async {
        let sounds = Self.sounds((1...4).map { "set-down-\($0)" } + ["check-1", "tick-1", "tick-2"])
        var before = -1, seen = Set<Int>()
        for _ in 0..<200 {
            let next = await sounds.next(.setDown)
            #expect(next != before && (0..<4).contains(next))
            before = next
            seen.insert(next)
        }
        #expect(seen.count == 4)
        #expect(await sounds.next(.check) == 0)
        let first = await sounds.next(.tick), second = await sounds.next(.tick), third = await sounds.next(.tick)
        #expect(first != second && first == third)
    }

    @Test func pickingUpAndDraggingAreSilent() {
        #expect(BoardSound.heard(for: .pickUp).isEmpty && BoardSound.heard(for: .hover).isEmpty)
        #expect(BoardSound.heard(for: .capture) == [.capture])
        #expect(BoardSound.heard(for: .check) == [.setDown, .check])
    }

    /// Files that are missing or damaged only leave the sound out.
    @Test func missingFilesAreNoProblem() async {
        #expect(BoardSounds(files: []).isEmpty)
        await BoardSounds(files: []).play(BoardSound.allCases)
        await Self.sounds(["set-down-1", "nonsense-1"]).play(BoardSound.allCases)
    }
}
