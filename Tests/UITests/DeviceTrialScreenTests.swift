import XCTest

/// The test screen of milestone 2. In the simulator nothing is connected; the screen is what's tested.
@MainActor
final class DeviceTrialScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-devices"]
    }

    private func square(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["square-\(name)"].firstMatch
    }

    private func audit() throws {
        try app.performAccessibilityAudit { issue in
            print("AUDIT", issue.compactDescription, issue.detailedDescription, issue.element?.debugDescription ?? "no element")
            return false
        }
    }

    func testTheBoardOnTheScreenMovesAndItCloses() {
        app.launch()
        XCTAssertTrue(app.buttons["run-link"].waitForExistence(timeout: 5))
        square("e2").tap()
        square("e4").tap()
        XCTAssertEqual(square("e4").label, "e4, white pawn")
        square("g8").press(forDuration: 0.05, thenDragTo: square("f6"))
        XCTAssertEqual(square("f6").label, "f6, black knight")
        app.buttons["close-devices"].tap()
        XCTAssertTrue(app.buttons["start-again"].waitForExistence(timeout: 5))
    }

    func testItPassesTheAccessibilityAudit() throws {
        app.launch()
        XCTAssertTrue(app.buttons["run-link"].waitForExistence(timeout: 5))
        sleep(1) // the sheet has finished rising
        try audit()
    }

    func testItPassesTheAccessibilityAuditInDark() throws {
        XCUIDevice.shared.appearance = .dark
        app.launch()
        XCTAssertTrue(app.buttons["run-link"].waitForExistence(timeout: 5))
        sleep(1)
        try audit()
    }

    func testItWorksAtTheLargestTextSize() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["close-devices"].waitForExistence(timeout: 5))
        for name in ["run-link", "run-cloud"] {
            var tries = 0
            while !app.buttons[name].isHittable && tries < 6 {
                app.swipeUp()
                tries += 1
            }
            XCTAssertTrue(app.buttons[name].isHittable, "\(name) can be reached")
        }
    }
}
