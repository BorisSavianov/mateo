import XCTest

/// The list of lessons and one of them.
@MainActor
final class LearnScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES"]
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), name, line: line)
        for _ in 0..<8 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testOpeningALesson() throws {
        app.launch()
        app.tabBars.buttons["Learn"].firstMatch.tap()
        XCTAssertTrue(element("lesson-what-now").waitForExistence(timeout: 10))
        keep("learn")
        try app.audit(inAList: true)
        press("lesson-what-now")
        XCTAssertTrue(element("lesson-title").waitForExistence(timeout: 10))
        XCTAssertTrue(element("square-b1").exists, "the board")
        keep("lesson")
        try app.audit()
        element("square-b1").tap()
        element("square-d2").tap()
        XCTAssertTrue(app.buttons["next-position"].waitForExistence(timeout: 10), "the listed answer solves it")
        keep("lesson-solved")
        try app.audit()
        press("close")
        XCTAssertTrue(element("lesson-what-now").waitForExistence(timeout: 10))
        XCTAssertTrue(element("lesson-what-now").label.contains("1 of 3"), element("lesson-what-now").label)
    }

    /// Whose move it is stays in view under the board, however large the words.
    func testTheLargestText() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.tabBars.buttons["Learn"].firstMatch.tap()
        press("lesson-what-now")
        XCTAssertTrue(element("lesson-title").waitForExistence(timeout: 10))
        keep("lesson-large")
        XCTAssertLessThanOrEqual(element("lesson-title").frame.maxY, app.buttons["hint"].firstMatch.frame.minY, "the heading is out of view")
        try app.audit()
    }
}
