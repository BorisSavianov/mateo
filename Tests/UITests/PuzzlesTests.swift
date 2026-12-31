import XCTest

/// Ten puzzles from the small collection made for the tests.
@MainActor
final class PuzzlesTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES", "-puzzles", "test", "-today", "2027-01-03"]
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), name, line: line)
        button.tap()
    }

    private func expect(_ element: XCUIElement, _ words: String, line: UInt = #line) {
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", words), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 10), .completed, "reads \(element.exists ? element.label : "nothing")", line: line)
    }

    /// By name: the identifiers SwiftUI puts on tab buttons are not always there.
    private func tab(_ name: String) -> XCUIElement { app.tabBars.buttons[name].firstMatch }

    private func open() {
        app.launch()
        XCTAssertTrue(tab("Puzzles").waitForExistence(timeout: 10))
        tab("Puzzles").tap()
    }

    func testTheFirstPuzzle() throws {
        open()
        press("start-puzzles")
        XCTAssertTrue(element("start-rating").waitForExistence(timeout: 5))
        try app.audit(inASheet: true)
        press("choose-start")
        expect(element("puzzle-title"), "to move")
        XCTAssertTrue(tab("Puzzles").waitForNonExistence(timeout: 3))
        try app.audit()
        press("show-solution")
        expect(element("puzzle-title"), "The solution")
        XCTAssertTrue(element("puzzle-rating").waitForExistence(timeout: 5))
        expect(element("puzzle-progress"), "Puzzle 1 of 10, 0 solved")
        try app.audit()
        press("look-again")
        press("next-puzzle")
        expect(element("puzzle-progress"), "Puzzle 2 of 10")
        press("close")
        press("start-puzzles") // asked only once
        expect(element("puzzle-title"), "to move")
    }

    func testHintsStepByStepAndCountAsMissed() throws {
        open()
        press("start-puzzles")
        press("choose-start")
        expect(element("puzzle-title"), "to move")
        press("hint")
        XCTAssertTrue(element("hint-words").waitForExistence(timeout: 5), "the idea comes first")
        expect(element("puzzle-progress"), "Puzzle 1 of 10, 0 solved")
        press("hint")
        expect(element("hint-words"), "Try the")
        try app.audit()
        press("hint")
        XCTAssertTrue(app.buttons["hint"].waitForNonExistence(timeout: 3), "there is no fourth step")
    }

    func testTodaysPuzzleIsDoneOnce() throws {
        open()
        press("daily")
        press("choose-start")
        press("show-solution")
        press("next-puzzle")
        expect(element("puzzle-title"), "0 of 1 solved")
        press("done")
        expect(element("daily"), "missed")
        XCTAssertFalse(element("daily").isEnabled)
        try app.audit()
    }

    /// The thing to press is above the tabs without scrolling, however large the words.
    func testTheMainButtonIsInViewAtTheLargestText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        open()
        let start = app.buttons["start-puzzles"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(start.frame.maxY, app.tabBars.firstMatch.frame.minY, "Start is under the tabs")
        tab("Play").tap()
        let new = app.buttons["new-game"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(new.frame.maxY, app.tabBars.firstMatch.frame.minY, "New game is under the tabs")
    }

    func testTheLargestText() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        open()
        XCTAssertTrue(element("daily").waitForExistence(timeout: 5))
        try app.audit()
        let start = app.buttons["start-puzzles"].firstMatch
        for _ in 0..<4 where !start.isHittable { app.swipeUp(velocity: .slow) }
        start.tap()
        let choose = app.buttons["choose-start"].firstMatch
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        for _ in 0..<4 where !choose.isHittable { app.swipeUp(velocity: .slow) }
        choose.tap()
        expect(element("puzzle-title"), "to move")
        let solution = app.buttons["show-solution"].firstMatch
        XCTAssertTrue(solution.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(solution.frame.maxY, app.frame.maxY, "Show the solution is off the screen")
        try app.audit()
        press("show-solution")
        let title = element("puzzle-title"), next = app.buttons["next-puzzle"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(title.frame.maxY, next.frame.minY, "the buttons don't cover how it went")
        press("next-puzzle")
    }

    /// Without the collection only what comes from your own games is offered.
    func testWithoutACollection() throws {
        app.launchArguments = ["-fresh", "YES", "-puzzles", "none"]
        open()
        XCTAssertTrue(element("own").waitForExistence(timeout: 5))
        XCTAssertFalse(element("daily").exists)
        XCTAssertFalse(element("start-puzzles").exists)
        try app.audit()
    }

    /// What the puzzles leave on Progress, and what it says before there's anything.
    func testProgress() throws {
        app.launch()
        tab("Progress").tap()
        XCTAssertTrue(app.buttons["go-to-puzzles"].waitForExistence(timeout: 10))
        try app.audit()
        press("go-to-puzzles")
        press("daily")
        press("choose-start")
        press("show-solution")
        press("next-puzzle")
        press("done")
        tab("Progress").tap()
        XCTAssertTrue(element("puzzle-rating").waitForExistence(timeout: 5))
        expect(element("practice-days"), "1 day, of practice in ")
        expect(element("strength"), "after 10 more finished games")
        try app.audit()
    }

    /// A number broken in two reads as two numbers. Two lines of it are over 300 points tall.
    func testAFourDigitRatingStandsOnOneLine() {
        app.launchArguments += ["-practice", "sample", "-counted", "12"]
        app.launch()
        tab("Progress").tap()
        XCTAssertTrue(element("puzzle-rating").waitForExistence(timeout: 10))
        XCTAssertLessThan(element("puzzle-rating").frame.height, 220, "the rating stands on one line: \(element("puzzle-rating").label)")
    }

    /// The words beside the rating go under it when they're large, and the graph stays in reach.
    func testTheRatingsNameIsNotSqueezedByTheLargestText() {
        app.launchArguments += ["-practice", "sample", "-counted", "12",
                                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        tab("Progress").tap()
        XCTAssertTrue(element("puzzle-rating").waitForExistence(timeout: 10))
        XCTAssertLessThan(element("puzzle-rating").frame.height, 450, "the name wraps letter by letter")
        XCTAssertTrue(app.staticTexts["curve-range"].exists, "the graph's dates are words of their own at this size")
    }
}
