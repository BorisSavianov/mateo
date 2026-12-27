import XCTest

/// Scanning a board, with a pretend camera and download.
@MainActor
final class ScanScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
    }

    private func launch(_ script: String, textSize: String? = nil) {
        app.launchArguments = ["-fresh", "YES", "-screen", "games", "-scan", script]
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
        press("more")
        press("Scan a board")
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }
    private func words(_ text: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }

    private func appears(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element)", line: line)
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), name, line: line)
        for _ in 0..<8 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    func testFromTheQuestionToTheAnalysisBoard() throws {
        launch("offer")
        appears(words("23 MB"))
        appears(words("noncommercial"))
        keep("offer")
        try app.audit()
        press("agree")
        appears(element("viewfinder"))
        keep("camera")
        try app.audit()
        press("take-photo")
        appears(words("worth a second look"))
        keep("check")
        XCTAssertEqual(element("square-c5").value as? String, "Worth a second look")
        try app.audit()
        // The board has no bishop there.
        press("Take a piece away")
        for _ in 0..<4 where !element("square-c5").isHittable { app.swipeDown() }
        element("square-c5").tap()
        XCTAssertEqual(element("square-c5").label, "c5, empty")
        XCTAssertEqual(element("square-c5").value as? String, "")
        press("setup-done")
        appears(element("status"))
        XCTAssertEqual(element("status").label, "White to move")
        press("play-from-here")
        appears(element("from-position"))
        keep("new")
        XCTAssertFalse(element("choose-opening").exists)
        press("start-game")
        appears(element("square-c5"))
        XCTAssertEqual(element("square-c5").label, "c5, empty")
    }

    func testAnotherPhotoAndAQuarterTurn() {
        launch("board")
        press("take-photo")
        appears(element("square-e1"))
        XCTAssertEqual(element("square-e1").label, "e1, white king")
        press("turn-quarter")
        for _ in 0..<4 where !element("square-a4").isHittable { app.swipeDown() }
        XCTAssertEqual(element("square-a4").label, "a4, white king")
        press("new-photo")
        appears(element("viewfinder"))
        press("close")
        appears(words("No games yet"))
    }

    func testNoBoardInThePicture() throws {
        launch("empty")
        press("take-photo")
        appears(words("No board found"))
        try app.audit()
        press("by-hand")
        appears(words("Set up a position"))
        appears(element("setup-done"))
    }

    func testAStoppedDownload() throws {
        launch("stopped")
        press("agree")
        appears(words("The download stopped"))
        try app.audit()
        press("go-on")
        appears(words("The download stopped"))
    }

    func testWithoutTheCamera() throws {
        launch("refused")
        appears(words("can't use the camera"))
        appears(app.buttons["Open Settings"])
        try app.audit()
    }

    func testTheLargestWords() {
        launch("offer", textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        press("agree")
        press("take-photo")
        appears(element("square-e1"))
        keep("large")
        press("setup-done")
        appears(element("status"))
    }

    func testHeldSideways() {
        launch("board")
        XCUIDevice.shared.orientation = .landscapeLeft
        press("take-photo")
        appears(element("square-e1"))
        keep("sideways")
        XCUIDevice.shared.orientation = .portrait
    }
}
