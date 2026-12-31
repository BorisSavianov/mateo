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
        XCTAssertTrue(app.buttons["open-moments"].firstMatch.waitForExistence(timeout: 180), "the review ends", line: line)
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

    private func audit(line: UInt = #line) throws { try app.audit(withNumbers: true, line: line) }

    private func walk(dark: Bool = false, name: String) throws {
        finished()
        keep("\(name)-summary")
        try audit()
        press("open-moments")
        XCTAssertTrue(element("find-better").waitForExistence(timeout: 5))
        XCTAssertFalse(element("best-lines").exists, "the lines would give the better move away")
        keep("\(name)-moments")
        try audit()
        press("next-moment")
        press("All moves")
        XCTAssertTrue(element("move-title").waitForExistence(timeout: 5))
        keep("\(name)-moves")
        try app.audit(overCutRows: true, withNumbers: true)
    }

    func testTheReviewOfAGame() throws {
        app.launch()
        finished()
        reads("headline", "You lost in 22 moves")
        XCTAssertTrue(element("advantage-graph").exists)
        let accuracy = element("accuracy")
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
        // The next thing to do is in view without scrolling.
        let find = app.buttons["find-better"].firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(find.frame.maxY, app.frame.maxY, "Find a better move is off the screen")
        keep("largest-moments")
        try audit()
        press("review-tabs")
        press("All moves")
        keep("largest-moves")
        try audit()
    }

    private func move(_ from: String, _ to: String) {
        element("square-\(from)").tap()
        element("square-\(to)").tap()
    }

    /// The first key moment is 14.Bb2, and the engine's move there is 14.b5.
    func testFindingABetterMove() throws {
        app.launch()
        finished()
        press("open-moments")
        reads("move-title", "14.Bb2 was a mistake")
        press("find-better")
        reads("try-state", "White to move")
        press("hint")
        XCTAssertTrue(element("hint-words").waitForExistence(timeout: 5), "the idea comes first")
        move("a4", "a5")
        reads("try-state", "a5 is")
        XCTAssertTrue(app.buttons["take-back-try"].waitForExistence(timeout: 5), "the move stays until you take it back")
        keep("moment-wrong")
        try audit()
        press("take-back-try")
        reads("try-state", "White to move")
        move("b4", "b5")
        reads("try-state", "b5 is the best move.")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 5))
        keep("moment-right")
        try audit()
        press("show-me")
        sleep(3)
        keep("moment-shown")
        press("next-moment")
        XCTAssertTrue(element("find-better").waitForExistence(timeout: 5))
        press("previous-moment")
        reads("move-title", "14.Bb2")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 5), "an answer stays")
        for _ in 0..<12 where app.buttons["next-moment"].firstMatch.exists { press("next-moment") }
        press("back-to-summary")
        XCTAssertTrue(element("headline").waitForExistence(timeout: 5))
    }

    /// The first key moment is a slip with no proven reason, so "What's the plan?" is open there: the board speaks,
    /// and nothing gives the better move away.
    /// The reading is about the position before the move, whatever was on the board.
    func testTheReadingAfterYouFindTheMove() throws {
        app.launch()
        finished()
        press("open-moments")
        press("plan") // back to the move
        press("find-better")
        move("b4", "b5")
        reads("try-state", "b5 is the best move.")
        press("plan")
        XCTAssertTrue(element("reading").waitForExistence(timeout: 30))
        reads("square-b4", "pawn")
        press("All moves")
        reads("square-c1", "bishop") // Bb2 is not yet played where the reading is shown
    }

    func testAQuietSlipIsRead() throws {
        app.launch()
        finished()
        press("open-moments")
        reads("move-title", "14.Bb2")
        XCTAssertTrue(element("reading").waitForExistence(timeout: 30), "the position is read without being asked")
        let line = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Best line'")).firstMatch
        XCTAssertFalse(line.exists, "the best line would give the answer away")
        XCTAssertFalse(element("best-lines").exists)
        keep("plan-before-answering")
        try audit()
        press("plan") // back to the move
        XCTAssertTrue(element("reading").waitForNonExistence(timeout: 5))
        press("plan")
        XCTAssertTrue(element("reading").waitForExistence(timeout: 30), "and when asked")
        press("plan")
        press("find-better")
        press("show-me")
        press("plan")
        XCTAssertTrue(line.waitForExistence(timeout: 30), "once answered, the line is told")
        keep("plan-answered")
        try audit()
        press("lesson-link")
        XCTAssertTrue(element("lesson-title").waitForExistence(timeout: 10), "the lesson, over the review")
        XCTAssertTrue(element("square-a1").exists, "and its board")
        keep("plan-lesson")
        press("close")
        XCTAssertTrue(element("reading").waitForExistence(timeout: 10), "closing it returns to the reading")
        press("next-moment")
        XCTAssertFalse(line.waitForExistence(timeout: 2), "the next moment starts unanswered")
    }

    func testALineOfYourOwn() throws {
        app.launch()
        finished()
        press("open-moves")
        reads("move-title", "1.e4")
        press("next-move")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 30), "the engine's lines for any position")
        keep("moves-lines")
        move("d2", "d4")
        reads("move-title", "Your line")
        XCTAssertTrue(app.buttons["2.d4"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("your-move").waitForExistence(timeout: 30), "your own move gets a name")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 30))
        keep("your-line")
        try app.audit(overCutRows: true)
        press("previous-move")
        reads("move-title", "1…e5")
        app.buttons["2.d4"].firstMatch.tap()
        reads("move-title", "Your line")
        press("remove-line")
        reads("move-title", "1…e5")
        XCTAssertFalse(app.buttons["2.d4"].waitForExistence(timeout: 2))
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
