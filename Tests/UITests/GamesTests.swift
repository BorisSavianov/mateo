import XCTest

/// Games, a saved game, Recently Deleted and the analysis board, each shown on its own.
@MainActor
final class GamesTests: XCTestCase {
    private var app: XCUIApplication!
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-fresh", "YES"]
    }

    private func launch(_ screen: String = "games", sample: Bool = true, on: String? = nil, textSize: String? = nil, more: [String] = []) {
        app.launchArguments += ["-screen", screen] + more
        if sample { app.launchArguments += ["-import", "sample"] }
        if let on { app.launchArguments += ["-on", on] }
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }
    private func square(_ name: String) -> XCUIElement { element("square-\(name)") }
    private var lines: XCUIElementQuery { app.buttons.matching(identifier: "game-line") }
    private func line(_ words: String) -> XCUIElement { lines.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch }
    private func words(_ text: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }

    private func appears(_ element: XCUIElement, _ name: String = "", line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), name, line: line)
    }

    private func reads(_ element: XCUIElement, _ label: String, line: UInt = #line) {
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 10), .completed, "reads \(element.exists ? element.label : "nothing")", line: line)
    }

    private func counts(_ count: Int, line: UInt = #line) {
        let counted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == \(count)"), object: lines)
        XCTAssertEqual(XCTWaiter.wait(for: [counted], timeout: 10), .completed, "\(lines.count) games", line: line)
    }

    private func press(_ name: String, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        appears(button, name, line: line)
        // What doesn't fit is reached by scrolling.
        for _ in 0..<8 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    func testAnEmptyListSaysWhatWillAppear() throws {
        launch(sample: false)
        appears(words("No games yet"))
        appears(app.buttons["Play a game"])
        appears(app.buttons["import"])
        try app.audit()
    }

    func testImportingAsksWhichPlayerYouAre() throws {
        launch(sample: false, on: "import")
        appears(words("3 of 4 games added"))
        appears(words("Game 4 has an illegal move at move 2."))
        appears(words("Which player are you?"))
        try app.audit()
        press("Me, 2 games")
        press("import-done")
        counts(3)
        appears(line("Won in 4 moves"))
    }

    func testSearchingAndFiltering() throws {
        launch()
        counts(3)
        let field = app.textFields["search"] // the keyboard has a key of the same name
        field.tap()
        field.typeText("won")
        counts(1)
        appears(line("Won in 4 moves"))
        press("Clear search")
        counts(3)
        press("Result")
        press("Lost")
        counts(1)
        appears(line("Lost in 10 moves"))
    }

    /// Through the system's own file windows, both ways.
    func testAnExportedFileCanBeImportedAgain() {
        launch()
        counts(3)
        press("Add")
        press("Export all games")
        let save = app.buttons["DOCPicker.actionButton"]
        appears(save, "the system's save window")
        save.tap()
        // The simulator keeps the file from the last run.
        let replace = app.buttons["Replace"]
        if replace.waitForExistence(timeout: 3) { replace.tap() }
        press("Add")
        press("Import a PGN file")
        let file = app.cells.matching(NSPredicate(format: "label CONTAINS %@", "Mateo games")).firstMatch
        appears(file, "the saved file")
        file.tap()
        appears(words("3 were already in your games."))
        press("import-done")
        counts(3)
    }

    func testSteppingThroughAGame() throws {
        launch()
        line("Won in 4 moves").tap()
        appears(square("f7"))
        reads(square("f7"), "f7, white queen")
        press("previous-move")
        reads(square("f7"), "f7, black pawn")
        press("next-move")
        reads(square("f7"), "f7, white queen")
        try app.audit()
        press("close")
        counts(3)
    }

    func testAGameThatPlaysOnAfterADrawByRuleIsShownWhole() throws {
        launch()
        line("Draw in 5 moves").tap()
        appears(square("e5"))
        reads(square("e5"), "e5, black pawn")
        press("previous-move")
        reads(square("e5"), "e5, empty")
    }

    func testDeletingAndRestoring() throws {
        launch()
        line("Won in 4 moves").tap()
        press("more")
        press("Delete")
        press("confirm-delete")
        counts(2)
        press("recently-deleted")
        appears(words("30 days left"))
        try app.audit()
        press("restore")
        appears(words("Nothing deleted"))
        press("close")
        counts(3)
    }

    func testChoosingYourSide() throws {
        launch()
        line("Draw in 5 moves").tap()
        press("more")
        press("I played White")
        press("close")
        appears(line("Drew in 5 moves"))
    }

    func testReviewingASavedGame() throws {
        launch()
        XCTAssertEqual(line("Won in 4 moves").value as? String ?? "", "")
        line("Won in 4 moves").tap()
        let review = app.buttons["review"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(review.frame.maxY, app.frame.maxY, "Review is cut off")
        press("review")
        XCTAssertTrue(app.buttons["open-moves"].firstMatch.waitForExistence(timeout: 120), "the review ends")
        reads(element("headline"), "You won in 4 moves")
        press("close-review")
        reads(square("f7"), "f7, white queen")
        press("close")
        appears(line("Won in 4 moves"))
        let reviewed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'Reviewed'"), object: line("Won in 4 moves"))
        XCTAssertEqual(XCTWaiter.wait(for: [reviewed], timeout: 10), .completed, "the list has its graph")
        keepPicture("games-reviewed")
        try app.audit(inAList: true)
    }

    func testTheEngineOnTheAnalysisBoard() throws {
        launch("analysis", sample: false)
        appears(element("engine-switch"))
        XCTAssertFalse(element("best-lines").exists, "off at first")
        app.switches["engine-switch"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 30))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'line-'")).count, 3)
        keepPicture("analysis-lines")
        try app.audit()
        press("line-1")
        reads(element("status"), "Black to move")
        XCTAssertTrue(element("best-lines").waitForExistence(timeout: 30), "and the next position's")
    }

    func testAskingThePlanOnTheAnalysisBoard() throws {
        launch("analysis", sample: false)
        press("plan")
        XCTAssertTrue(element("reading").waitForExistence(timeout: 30))
        keepPicture("analysis-plan")
        try app.audit()
        square("e2").tap()
        square("e4").tap()
        XCTAssertTrue(element("reading").waitForNonExistence(timeout: 5), "a move closes it")
    }

    /// The first line stays when another one is played beside it, and any of them can be opened, shortened and removed.
    func testSeveralLinesOnTheAnalysisBoard() throws {
        launch("analysis", sample: false)
        appears(square("e2"))
        for (from, to) in [("e2", "e4"), ("e7", "e5"), ("g1", "f3")] { square(from).tap(); square(to).tap() }
        reads(square("f3"), "f3, white knight")
        press("previous-move")
        press("previous-move")
        reads(square("e5"), "e5, empty")
        square("c7").tap()
        square("c5").tap()
        reads(square("c5"), "c5, black pawn")
        let own = app.buttons["1…c5"].firstMatch
        // On a short screen the list is further down. A swipe on the board would pick up a piece.
        for _ in 0..<2 where !own.waitForExistence(timeout: 2) || !app.buttons["Nf3"].firstMatch.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.95))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.3)))
        }
        XCTAssertTrue(own.waitForExistence(timeout: 5), "the second line stands in the list")
        XCTAssertTrue(app.buttons["Nf3"].firstMatch.exists, "and the first one is still there")
        keepPicture("analysis-second-line")
        try app.audit(inAList: true)
        app.buttons["Nf3"].firstMatch.tap()
        reads(square("f3"), "f3, white knight")
        own.tap()
        reads(square("c5"), "c5, black pawn")
        press("previous-move")
        press("more")
        press("Remove what follows")
        XCTAssertFalse(own.waitForExistence(timeout: 1))
        XCTAssertFalse(app.buttons["Nf3"].exists)
        XCTAssertTrue(app.buttons["e4"].exists)
    }

    private func keepPicture(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testSettingUpAPositionAndAddingIt() throws {
        launch("analysis", sample: false)
        press("set-up")
        press("Clear")
        press("white king")
        square("e1").tap()
        press("black king")
        square("e8").tap()
        press("white pawn")
        square("e2").tap()
        reads(square("e2"), "e2, white pawn")
        try app.audit()
        press("setup-done")
        reads(square("e2"), "e2, white pawn")
        square("e2").tap()
        square("e4").tap()
        reads(square("e4"), "e4, white pawn")
        reads(element("status"), "Black to move")
        try app.audit(inAList: true)
        press("add-to-games")
        try app.audit()
        press("add")
        reads(element("status"), "Added to Games")
    }

    func testAPositionThatCantBeSaysWhy() {
        launch("analysis", sample: false)
        press("set-up")
        press("Clear")
        press("setup-done")
        reads(element("problem"), "Each side needs exactly one king.")
    }

    func testPastingAPosition() throws {
        launch("analysis", sample: false)
        press("fen")
        let field = element("fen-text")
        appears(field)
        try app.audit() // before the keyboard is up, whose own suggestions the check finds fault with
        press("Clear text")
        field.tap()
        field.typeText("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")
        press("load-fen")
        reads(square("e2"), "e2, white pawn")
        reads(square("d2"), "d2, empty")
    }

    func testEveryScreenPassesTheAuditInDark() throws {
        XCUIDevice.shared.appearance = .dark
        launch()
        counts(3)
        try app.audit(inAList: true)
        line("Won in 4 moves").tap()
        appears(square("f7"))
        try app.audit()
        press("close")
        press("more")
        press("Set up a position")
        press("set-up")
        appears(element("setup-done"))
        try app.audit()
        press("close")
        try app.audit()
    }

    func testAtTheLargestTextSize() throws {
        launch(textSize: Self.largest)
        appears(lines.firstMatch)
        try app.audit()
        lines.firstMatch.tap()
        appears(square("e2"))
        // The next thing to do is in view without scrolling.
        XCTAssertLessThanOrEqual(app.buttons["review"].firstMatch.frame.maxY, app.frame.maxY, "Review is off the screen")
        try app.audit()
        press("close")
        press("Add")
        press("Set up a position")
        appears(element("status"))
        try app.audit()
        press("set-up")
        appears(square("e2"))
        try app.audit()
    }
}
