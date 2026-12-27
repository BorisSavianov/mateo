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

    private func open() {
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Puzzles"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Puzzles"].tap()
    }

    func testTheFirstPuzzle() throws {
        open()
        press("start-puzzles")
        XCTAssertTrue(element("start-rating").waitForExistence(timeout: 5))
        try audit(inASheet: true)
        press("choose-start")
        expect(element("puzzle-title"), "to move")
        XCTAssertTrue(app.tabBars.firstMatch.waitForNonExistence(timeout: 3))
        try audit()
        press("show-solution")
        expect(element("puzzle-title"), "The solution")
        XCTAssertTrue(element("puzzle-rating").waitForExistence(timeout: 5))
        expect(element("puzzle-progress"), "Puzzle 1 of 10, 0 solved")
        try audit()
        press("look-again")
        press("next-puzzle")
        expect(element("puzzle-progress"), "Puzzle 2 of 10")
        press("close")
        press("start-puzzles") // asked only once
        expect(element("puzzle-title"), "to move")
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
        try audit()
    }

    func testTheLargestText() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        open()
        XCTAssertTrue(element("daily").waitForExistence(timeout: 5))
        try audit()
        let start = app.buttons["start-puzzles"].firstMatch
        for _ in 0..<4 where !start.isHittable { app.swipeUp(velocity: .slow) }
        start.tap()
        let choose = app.buttons["choose-start"].firstMatch
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        for _ in 0..<4 where !choose.isHittable { app.swipeUp(velocity: .slow) }
        choose.tap()
        expect(element("puzzle-title"), "to move")
        try audit()
        press("show-solution")
        press("next-puzzle")
    }

    /// Without the collection only what comes from your own games is offered.
    func testWithoutACollection() throws {
        app.launchArguments = ["-fresh", "YES", "-puzzles", "none"]
        open()
        XCTAssertTrue(element("own").waitForExistence(timeout: 5))
        XCTAssertFalse(element("daily").exists)
        XCTAssertFalse(element("start-puzzles").exists)
        try audit()
    }

    /// A sheet scrolls once its words are too large for it, which the check takes for clipping. testTheLargestText
    /// uses the sheet at that size.
    private func audit(inASheet: Bool = false) throws {
        sleep(1) // nothing is still coming in or going out
        let bar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .null
        try app.performAccessibilityAudit { issue in
            // Words that scroll under the tab bar's glass are measured through it.
            if inASheet, issue.auditType == .textClipped { return true }
            if issue.auditType == .contrast, let element = issue.element, element.frame.intersects(bar) { return true }
            print("AUDIT", issue.compactDescription, issue.detailedDescription, issue.element?.debugDescription ?? "no element")
            return false
        }
    }
}
