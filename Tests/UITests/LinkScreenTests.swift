import XCTest

/// Playing someone on your other device, with a pretend one inside the app.
@MainActor
final class LinkScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES"]
    }

    private func launch(_ script: String, turnOn: Bool = true) {
        app.launchArguments += ["-table", script]
        app.launch()
        press("play-someone")
        if turnOn { press("link-on") }
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 8), name, line: line)
        for _ in 0..<6 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func see(_ name: String, line: UInt = #line) {
        XCTAssertTrue(element(name).waitForExistence(timeout: 8), name, line: line)
    }

    private func expect(_ element: XCUIElement, _ words: String, line: UInt = #line) {
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", words), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 10), .completed, "reads \(element.exists ? element.label : "nothing")", line: line)
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// On the screen without scrolling, clear of the bar that goes Home.
    private func seenWhole(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertLessThanOrEqual(button.frame.maxY, app.frame.maxY - 34, "\(name) is cut off", line: line)
    }

    private func move(_ from: String, _ to: String) {
        element("square-\(from)").tap()
        element("square-\(to)").tap()
    }

    private func inviteAsWhite() {
        see("nearby")
        app.buttons["White"].firstMatch.tap()
        press("invite")
        see("square-e2")
    }

    func testAGameWithADrawOfferAndALostLink() throws {
        launch("accept e7e5 offer lose")
        see("nearby")
        try app.audit()
        keep("nearby")
        inviteAsWhite()
        expect(element("tray-white"), "Your move")
        move("e2", "e4")
        see("draw-offer")
        try app.audit()
        keep("draw-offer")
        press("decline-draw")
        see("link-lost")
        expect(element("tray-black"), "Looking for it again")
        expect(element("tray-white"), "Clocks paused")
        try app.audit()
        keep("link-lost")
        seenWhole("finish-later")
        press("finish-later")
        press("close")
        expect(element("continue"), "Continue")
    }

    func testAGameToMateAndItsReview() throws {
        launch("accept e7e5 b8c6 g8f6")
        inviteAsWhite()
        for (from, to, reply) in [("e2", "e4", "e5"), ("f1", "c4", "c6"), ("d1", "h5", "f6")] {
            move(from, to)
            expect(element("tray-black"), reply)
        }
        move("h5", "f7")
        see("review")
        keep("link-over")
        seenWhole("done")
        press("done")
        see("nearby")
    }

    func testAnInvitationOnPlay() throws {
        app.launchArguments += ["-table", "invite-w-600+0 e2e4"]
        app.launch()
        press("play-someone")
        press("link-on")
        see("invitation")
        press("close")
        expect(element("invitation"), "You play Black. 10 min.")
        try app.audit()
        keep("invitation")
        press("accept")
        expect(element("tray-black"), "Your move")
    }

    func testPairingWithACode() throws {
        launch("pair accept")
        see("pair")
        try app.audit()
        keep("looking")
        press("pair")
        expect(element("pairing-code"), "4 0 2 8 1 7")
        try app.audit()
        keep("pairing")
        press("code-matches")
        see("nearby")
    }

    func testARefusedNetworkIsExplained() throws {
        launch("refused", turnOn: false)
        try app.audit()
        keep("first-time")
        press("link-on")
        expect(element("link-refused"), "Local Network")
        try app.audit()
    }

    func testEveryStepInDarkAndLargestText() throws {
        XCUIDevice.shared.appearance = .dark
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        launch("accept e7e5 lose")
        see("nearby")
        keep("large-nearby")
        // From the top, as the screen is first seen: the next thing to do is in view without scrolling.
        for _ in 0..<3 { app.swipeDown() }
        seenWhole("invite")
        press("White")
        press("invite")
        see("square-e2")
        keep("large-game")
    }
}
