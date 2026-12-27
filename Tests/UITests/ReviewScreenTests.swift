import XCTest

/// The review of a real game from the first move to the screens that show it, with the app's own engines.
@MainActor
final class ReviewScreenTests: XCTestCase {
    private var app: XCUIApplication!
    /// Twenty-two moves a side, with mistakes by both.
    private static let game = "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3 h7h6 e1g1 f8c5 c2c3 e8g8 h2h3 d7d6 a2a3 c8e6 c4e6 f7e6 a3a4 d6d5 "
        + "b2b4 c5d6 e4d5 e6d5 d1b3 g8h8 c1b2 e5e4 d3e4 d5e4 f3h2 d6e5 b1a3 d8d2 a3c4 e5h2 g1h1 d2f4 g2g3 h2g3 f2g3 f4g3 f1g1 g3h3"
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES", "-review", Self.game, "-result", "0-1:resignation"]
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), name, line: line)
        // What doesn't fit is reached by scrolling, from beside the board.
        for _ in 0..<6 where !button.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.93))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.45)))
        }
        button.tap()
    }

    private func finished(line: UInt = #line) {
        XCTAssertTrue(app.buttons["open-moves"].firstMatch.waitForExistence(timeout: 180), "the review ends", line: line)
    }

    private func reads(_ name: String, _ words: String, line: UInt = #line) {
        let element = element(name)
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", words), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 10), .completed, "reads \(element.exists ? element.label : "nothing")",
                       line: line)
    }

    private func keep(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func audit(dark: Bool = false) throws {
        sleep(1) // nothing is still coming in or going out
        try app.performAccessibilityAudit { issue in
            // On the dark page's soft light the check also reports words that a picture shows at more than 8 to 1.
            // ContrastTests measures every colour there instead. See BoardScreenTests too.
            if dark, issue.auditType == .contrast { return true }
            print("AUDIT", issue.compactDescription, issue.detailedDescription, issue.element?.debugDescription ?? "no element")
            return false
        }
    }

    private func walk(dark: Bool = false, name: String) throws {
        finished()
        keep("\(name)-summary")
        try audit(dark: dark)
        press("open-moments")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 5))
        keep("\(name)-moments")
        try audit(dark: dark)
        press("next-moment")
        press("All moves")
        XCTAssertTrue(element("move-title").waitForExistence(timeout: 5))
        keep("\(name)-moves")
        try audit(dark: dark)
    }

    func testTheReviewOfAGame() throws {
        app.launch()
        finished()
        reads("headline", "You lost in 22 moves")
        XCTAssertTrue(element("advantage-graph").exists)
        let accuracy = element("accuracy-white")
        XCTAssertTrue(accuracy.label.hasPrefix("Accuracy, You: "), accuracy.label)
        XCTAssertFalse(accuracy.label.hasSuffix("–"), accuracy.label)
        try walk(name: "light")
        press("Summary")
        press("open-moves")
        reads("move-title", "1.e4")
        press("next-move")
        reads("move-title", "1…e5")
        press("previous-move")
        reads("move-title", "1.e4")
        press("close-review")
        XCTAssertTrue(app.staticTexts["Closed"].waitForExistence(timeout: 5))
    }

    func testInDark() throws {
        XCUIDevice.shared.appearance = .dark
        app.launch()
        try walk(dark: true, name: "dark")
    }

    func testAtTheLargestTextSize() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", Self.largest]
        app.launch()
        finished()
        keep("largest-summary")
        try audit()
        press("open-moments")
        XCTAssertTrue(element("move-title").waitForExistence(timeout: 5))
        keep("largest-moments")
        try audit()
        press("review-tabs")
        press("All moves")
        keep("largest-moves")
        try audit()
    }

    func testStoppingAndGoingOn() throws {
        app.launch()
        press("stop-review")
        reads("review-progress", "Stopped at move")
        keep("stopped")
        try audit()
        press("continue-review")
        finished()
    }

    func testOnItsSide() throws {
        app.launch()
        finished()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        press("open-moments")
        XCTAssertTrue(app.buttons["next-moment"].isHittable)
        keep("landscape")
        try audit()
    }
}
