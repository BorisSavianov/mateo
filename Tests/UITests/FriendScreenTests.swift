import XCTest

/// Playing a friend over a call, with a pretend call and friend inside the app.
@MainActor
final class FriendScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES"]
    }

    private func launch(_ script: String) {
        app.launchArguments += ["-call", script]
        app.launch()
        press("play-friend")
        press("start-shareplay")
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

    private func move(_ from: String, _ to: String) {
        element("square-\(from)").tap()
        element("square-\(to)").tap()
    }

    private func inviteAsWhite() {
        see("nearby")
        press("White")
        press("invite")
        see("square-e2")
    }

    func testAGameThatYouLeave() throws {
        launch("accept e7e5")
        see("nearby")
        try app.audit()
        keep("friend-here")
        inviteAsWhite()
        move("e2", "e4")
        expect(element("tray-black"), "e5")
        expect(element("tray-black"), "Your friend")
        try app.audit()
        keep("friend-game")
        press("leave-game")
        press("confirm-leave")
        expect(element("link-note"), "kept without a result")
        press("close")
        see("play-friend")
    }

    func testAGameToMate() throws {
        launch("accept e7e5 b8c6 g8f6")
        inviteAsWhite()
        for (from, to, reply) in [("e2", "e4", "e5"), ("f1", "c4", "c6"), ("d1", "h5", "f6")] {
            move(from, to)
            expect(element("tray-black"), reply)
        }
        move("h5", "f7")
        see("review")
        keep("friend-over")
        press("done")
        see("nearby")
        press("stop-shareplay")
        see("start-shareplay")
    }

    func testTheCallEndsInTheMiddleOfAGame() throws {
        launch("accept e7e5 end")
        inviteAsWhite()
        move("e2", "e4")
        expect(element("link-lost"), "The call has ended")
        try app.audit()
        keep("friend-ended")
        press("leave-game")
        see("start-shareplay")
    }

    func testAnInvitationOnPlay() throws {
        launch("invite-w-600+0 e2e4")
        see("invitation")
        press("close")
        expect(element("invitation"), "Your friend invites you to a game. You play Black. 10 min.")
        try app.audit()
        keep("friend-invitation")
        press("accept")
        expect(element("tray-black"), "Your move")
    }

    func testEveryStepInDarkAndLargestText() throws {
        XCUIDevice.shared.appearance = .dark
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL", "-call", "accept e7e5"]
        app.launch()
        press("play-friend")
        keep("large-friend-way")
        press("start-shareplay")
        see("nearby")
        keep("large-friend-here")
        press("White")
        press("invite")
        see("square-e2")
        keep("large-friend-game")
    }
}
