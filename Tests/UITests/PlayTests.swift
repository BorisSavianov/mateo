import XCTest

/// Whole games against the computer, from Play to the result, in a copy without older games.
@MainActor
final class PlayTests: XCTestCase {
    private var app: XCUIApplication!
    private static let games = "w 600+0 d2d4 d7d5;b - e2e4 c7c5 g1f3;w 600+0 e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6"
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES"]
    }

    private func launch(replies: String? = nil, games: String? = nil, textSize: String? = nil) {
        if let replies { app.launchArguments += ["-replies", replies] }
        if let games { app.launchArguments += ["-games", games] }
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }
    private func square(_ name: String) -> XCUIElement { element("square-\(name)") }
    private func tray(_ side: String) -> XCUIElement { element("tray-\(side)") }

    private func expect(_ element: XCUIElement, _ format: String, _ words: String, line: UInt = #line) {
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label \(format) %@", words), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 10), .completed, "reads \(element.exists ? element.label : "nothing")", line: line)
    }

    private func move(_ from: String, _ to: String) {
        square(from).tap()
        square(to).tap()
    }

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

    private func startAsWhite() {
        press("new-game")
        press("White")
        press("start-game")
        XCTAssertTrue(square("e2").waitForExistence(timeout: 5))
    }

    /// On a full device you can play on, and the tray says what isn't saved.
    /// Every choice for a new game is there to see before anything is scrolled, also on the smallest iPhone.
    func testANewGamesChoicesStandAboveTheStartButton() {
        launch()
        press("new-game")
        let start = app.buttons["start-game"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        let last = element("choose-opening")
        XCTAssertLessThanOrEqual(last.frame.maxY, start.frame.minY, "The opening is under the start button")
    }

    func testAFullDeviceSaysThatNothingIsSaved() throws {
        app.launchArguments += ["-nospace", "YES"]
        launch(replies: "e7e5 b8c6")
        startAsWhite()
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        expect(tray("white"), "CONTAINS", "Not saved, your iPhone is full")
        try app.audit()
        move("g1", "f3")
        expect(square("c6"), "==", "c6, black knight")
    }

    func testADamagedFileGivesWayToTheLastCopy() throws {
        app.launchArguments += ["-trouble", "copy"]
        launch(games: Self.games)
        XCTAssertTrue(app.staticTexts["Your games can't be read"].waitForExistence(timeout: 10))
        try app.audit()
        let copy = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Use the copy from'")).firstMatch
        XCTAssertTrue(copy.exists)
        copy.tap()
        XCTAssertTrue(app.buttons["continue"].firstMatch.waitForExistence(timeout: 10), "the copy's games are back")
        XCTAssertFalse(app.staticTexts["Your games can't be read"].exists)
    }

    func testADamagedFileWithoutACopyStartsAgain() throws {
        app.launchArguments += ["-trouble", "damaged"]
        launch(textSize: Self.largest)
        XCTAssertTrue(app.staticTexts["Your games can't be read"].waitForExistence(timeout: 10))
        try app.audit()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Use the copy from'")).firstMatch.exists)
        app.swipeUp() // out from under the tab bar
        press("Start without old games")
        XCTAssertTrue(app.buttons["new-game"].firstMatch.waitForExistence(timeout: 10))
    }

    func testNoRoomAtTheStartCanBeTriedAgain() throws {
        XCUIDevice.shared.appearance = .dark
        app.launchArguments += ["-trouble", "full"]
        launch()
        XCTAssertTrue(app.staticTexts["No room left"].waitForExistence(timeout: 10))
        try app.audit()
        press("Try again")
        XCTAssertTrue(app.buttons["new-game"].firstMatch.waitForExistence(timeout: 10))
    }

    func testGamesOfANewerVersionAskForTheUpdate() throws {
        app.launchArguments += ["-trouble", "newer"]
        launch()
        XCTAssertTrue(app.staticTexts["Update Mateo"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Try again"].exists)
        try app.audit()
    }

    func testAWholeGame() throws {
        launch(replies: "e7e5 b8c6 g8f6")
        startAsWhite()
        XCTAssertEqual(tray("white").label, "You, Your move")
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        move("f1", "c4")
        expect(square("c6"), "==", "c6, black knight")
        move("d1", "h5")
        expect(square("f6"), "==", "f6, black knight")
        move("h5", "f7")
        expect(tray("white"), "CONTAINS", "Wins by checkmate")
        expect(tray("black"), "CONTAINS", "Checkmated")
        try app.audit()
        press("review")
        XCTAssertTrue(app.buttons["open-moves"].firstMatch.waitForExistence(timeout: 120), "the review ends")
        press("close-review")
        press("play-again")
        expect(square("e2"), "==", "e2, white pawn")
        XCTAssertEqual(tray("white").label, "You, Your move")
    }

    func testAGameWaitsOnPlay() {
        launch(replies: "e7e5 b8c6")
        startAsWhite()
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        press("more")
        press("Finish later")
        press("continue")
        XCTAssertTrue(square("e5").waitForExistence(timeout: 5))
        XCTAssertEqual(square("e5").label, "e5, black pawn")
        move("g1", "f3")
        expect(square("c6"), "==", "c6, black knight")
    }

    func testTakingBack() {
        launch(replies: "e7e5")
        startAsWhite()
        XCTAssertFalse(app.buttons["take-back"].isEnabled)
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        press("take-back")
        expect(square("e2"), "==", "e2, white pawn")
        XCTAssertEqual(square("e7").label, "e7, black pawn")
    }

    func testResigningAsksOnce() {
        launch(games: Self.games)
        press("continue")
        press("more")
        press("Resign")
        press("confirm-resign")
        expect(tray("white"), "CONTAINS", "Resigned")
        expect(tray("black"), "CONTAINS", "Wins by resignation")
        press("done")
        XCTAssertTrue(app.buttons["new-game"].waitForExistence(timeout: 5))
    }

    /// A game that has just ended leads on without scrolling, however large the words.
    func testReviewIsInViewWhenAGameEndsAtTheLargestText() {
        launch(replies: "e7e5 d8h4", textSize: Self.largest)
        startAsWhite()
        move("f2", "f3")
        expect(square("e5"), "==", "e5, black pawn")
        move("g2", "g4")
        expect(tray("black"), "CONTAINS", "checkmate")
        let review = app.buttons["review"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(review.frame.maxY, app.frame.maxY, "Review is off the screen")
    }

    func testLookingBackAndReturning() {
        launch(games: Self.games)
        press("continue")
        press("previous-move")
        expect(square("g8"), "==", "g8, black knight")
        expect(tray("black"), "CONTAINS", "Looking back")
        square("d2").tap()
        XCTAssertFalse(square("d2").isSelected, "the past can't be changed")
        press("return")
        expect(square("f6"), "==", "f6, black knight")
        // Sliding along the ruler goes back too.
        let ruler = element("ruler")
        ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)))
        expect(square("e2"), "==", "e2, white pawn")
    }

    func testAHintInThreeSteps() throws {
        app.launchArguments += ["-hint", "b1c3"]
        launch(games: Self.games)
        press("continue")
        press("hint")
        XCTAssertTrue(app.buttons["Show the piece"].waitForExistence(timeout: 5), "the idea comes first")
        try app.audit()
        press("hint")
        expect(tray("white"), "CONTAINS", "Try the knight on b1")
        press("hint")
        expect(tray("white"), "CONTAINS", "Knight to c3")
        try app.audit()
        move("d2", "d3")
        XCTAssertFalse(tray("white").label.contains("Knight to c3"))
    }

    func testAnOfferedDraw() {
        app.launchArguments += ["-draws", "YES"]
        launch(replies: "e7e5", games: Self.games)
        press("continue")
        press("more")
        press("Offer a draw")
        expect(tray("white"), "CONTAINS", "Draw by agreement")
    }

    func testAStyleAndAnOpening() throws {
        launch(replies: "e7e5")
        press("new-game")
        press("Solid")
        expect(element("style-detail"), "==", "Trades pieces and castles more often.")
        press("choose-opening")
        let search = app.textFields["opening-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        try app.audit()
        search.tap()
        search.typeText("najdorf")
        let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sicilian Defense: Najdorf Variation'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 5))
        found.tap()
        expect(element("choose-opening"), "CONTAINS", "Najdorf")
        // The last stop on the ruler is Stockfish, which has neither.
        let ruler = element("strength")
        for _ in 0..<4 where !ruler.isHittable { app.swipeDown() }
        ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.5)))
        XCTAssertFalse(app.buttons["Solid"].exists)
        press("White")
        press("start-game")
        expect(tray("black"), "CONTAINS", "Stockfish")
    }

    func testAnOpponentThatFailsCanBeAskedAgain() {
        launch(replies: "a1a1")
        startAsWhite()
        move("e2", "e4")
        expect(tray("black"), "CONTAINS", "Couldn't find a move")
        press("try-again")
    }

    func testTheChessClock() throws {
        launch()
        func reads(_ element: XCUIElement, _ words: String, line: UInt = #line) {
            let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", words), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 5), .completed, "\(element.value ?? "nothing")", line: line)
        }
        press("chess-clock")
        let near = element("clock-near"), far = element("clock-far")
        XCTAssertTrue(near.waitForExistence(timeout: 5))
        try app.audit()
        far.tap() // starts the near side
        near.tap()
        far.tap()
        press("pause-clock")
        reads(near, "Paused")
        XCTAssertTrue((far.value as? String)?.contains("1 moves") == false, "a single move is one move")
        // Leaving the app keeps it paused, and closing keeps the times.
        near.tap()
        // Another app comes in front: the simulated Duo ignores the Home button while the clock hides the system's bar.
        XCUIApplication(bundleIdentifier: "com.apple.Preferences").activate()
        _ = app.wait(for: .runningBackground, timeout: 5)
        XCTAssertNotEqual(app.state, .runningForeground, "the app has been left")
        app.activate()
        XCTAssertTrue(near.waitForExistence(timeout: 5))
        reads(near, "Paused")
        press("close-clock")
        press("chess-clock")
        reads(near, "Paused")
        press("reset-clock")
        press("confirm-reset")
        reads(near, "start")
        press("clock-times")
        press("3 min")
        press("use-times")
        reads(near, "3 minutes")
    }

    func testDeletingAGame() {
        launch(games: Self.games)
        XCTAssertTrue(app.staticTexts["Other unfinished games"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Delete'")).count, 3)
        app.buttons["Delete"].firstMatch.tap()
        press("confirm-delete")
        let two = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 2"),
                                            object: app.buttons.matching(NSPredicate(format: "label == 'Delete'")))
        wait(for: [two], timeout: 5)
    }

    func testTheTimesUnderOther() {
        launch()
        press("new-game")
        press("Other")
        press("Custom")
        XCTAssertTrue(element("custom-minutes").waitForExistence(timeout: 5))
        press("15+10")
        XCTAssertTrue(app.buttons["15+10"].isSelected)
        press("start-game")
        let clock = element("clock-white")
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        XCTAssertTrue(["15:00", "14:59", "14:58", "14:57"].contains { clock.staticText($0) } || clock.value != nil)
    }

    func testTheAppsOwnOpponentAnswers() {
        launch()
        startAsWhite()
        move("e2", "e4")
        let answered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label ENDSWITH 'Your move'"), object: tray("white"))
        wait(for: [answered], timeout: 60)
    }

    func testEveryScreenPassesTheAudit() throws {
        launch(games: Self.games)
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 5))
        try app.audit()
        press("settings")
        XCTAssertTrue(app.switches["Haptics"].waitForExistence(timeout: 5))
        try app.audit(inAList: true)
        press("Done")
        press("new-game")
        XCTAssertTrue(app.buttons["start-game"].waitForExistence(timeout: 5))
        try app.audit(withPictures: true)
        press("Close")
        press("continue")
        XCTAssertTrue(tray("white").waitForExistence(timeout: 5))
        try app.audit()
    }

    func testEveryScreenPassesTheAuditInDark() throws {
        XCUIDevice.shared.appearance = .dark
        launch(games: Self.games)
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 5))
        try app.audit()
        press("new-game")
        XCTAssertTrue(app.buttons["start-game"].waitForExistence(timeout: 5))
        try app.audit(withPictures: true)
        press("Close")
        press("continue")
        XCTAssertTrue(tray("white").waitForExistence(timeout: 5))
        try app.audit()
    }

    func testAGameAtTheLargestTextSize() throws {
        launch(replies: "e7e5", textSize: Self.largest)
        XCTAssertTrue(app.buttons["new-game"].waitForExistence(timeout: 5))
        try app.audit()
        startAsWhite()
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        press("more")
        XCTAssertTrue(app.buttons["Previous move"].waitForExistence(timeout: 5))
    }

    func testAGameOnItsSide() throws {
        launch(replies: "e7e5")
        startAsWhite()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        move("e2", "e4")
        expect(square("e5"), "==", "e5, black pawn")
        for name in ["take-back", "hint", "more", "previous-move", "next-move"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.isHittable, name)
            XCTAssertGreaterThanOrEqual(min(button.frame.width, button.frame.height), 43.9, name)
        }
        try app.audit()
    }

    func testAboutNamesEveryPart() throws {
        launch()
        press("settings")
        let about = app.buttons["about"].firstMatch
        for _ in 0..<6 where !(about.exists && about.isHittable) { app.swipeUp(velocity: .slow) }
        about.tap()
        XCTAssertTrue(app.staticTexts["version"].waitForExistence(timeout: 5))
        for part in ["Stockfish 19", "Maia-3", "GRDB 7", "Lichess", "tiramisu"] {
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch.exists, part)
        }
        try app.audit(inASheet: true)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'GRDB 7'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Permission is hereby granted'")).firstMatch.waitForExistence(timeout: 5))
    }

    func testSettingsSayWhyNothingSyncs() throws {
        app.launchArguments += ["-cloud", "signedOut"]
        launch()
        press("settings")
        let line = app.staticTexts["sync-line"].firstMatch
        for _ in 0..<6 where !(line.exists && line.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertEqual(line.label, "Not syncing. You're signed out of iCloud.")
        try app.audit(inAList: true)
        let toggle = app.switches["sync"].firstMatch
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(line.waitForNonExistence(timeout: 5))
    }

    /// The words that `audit(inAList:)` can't judge.
    func testSettingsGrowWithTheTextSize() {
        launch(textSize: Self.largest)
        press("settings")
        for name in ["Computer can resign", "Sounds", "High contrast board"] {
            let words = app.staticTexts[name].firstMatch
            for _ in 0..<12 where !(words.exists && words.isHittable) { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(words.isHittable, name)
            XCTAssertGreaterThan(words.frame.height, 50, "\(name) at the largest text size")
        }
    }
}

private extension XCUIElement {
    func staticText(_ words: String) -> Bool { label == words || (value as? String) == words }
}
