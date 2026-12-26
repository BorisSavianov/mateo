import XCTest

/// The screen as a person meets it. It drives the test version, never your own copy.
@MainActor
final class BoardScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        // Set here, not put back at the end of a test: a failed assertion skips what follows it.
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = .light
        app = XCUIApplication()
        app.launchArguments = ["-board"]
    }

    private func launch(position: String? = nil, textSize: String? = nil) {
        if let position { app.launchArguments += ["-position", position] }
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
    }

    private var isWide: Bool {
        app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height
    }

    /// A quarter turn, waiting for the window's shape to change over. Which way round is the wide one
    /// depends on the screen: on an open iPhone Duo it is the upright one.
    private func turnTheDevice() {
        let wasWide = isWide
        XCUIDevice.shared.orientation = .landscapeLeft
        let turned = XCTNSPredicateExpectation(predicate: NSPredicate { [unowned self] _, _ in
            MainActor.assumeIsolated { isWide != wasWide }
        }, object: nil)
        wait(for: [turned], timeout: 5)
        sleep(1) // a tap during the turn lands where the square was
    }

    private func holdWide() {
        if !isWide { turnTheDevice() }
    }

    private func square(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["square-\(name)"].firstMatch
    }

    private func tray(_ side: String) -> XCUIElement {
        app.descendants(matching: .any)["tray-\(side)"].firstMatch
    }

    /// For changes that arrive after something else has gone from the screen.
    private func expect(_ element: XCUIElement, toRead label: String, line: UInt = #line) {
        let read = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [read], timeout: 5), .completed, "reads \(element.label)", line: line)
    }

    private func move(_ from: String, _ to: String) {
        square(from).tap()
        square(to).tap()
    }

    func testPressAndPressMoves() {
        launch()
        move("e2", "e4")
        XCTAssertEqual(square("e4").label, "e4, white pawn")
        XCTAssertEqual(square("e2").label, "e2, empty")
        XCTAssertTrue(tray("black").label.contains("To move"))
    }

    func testDraggingMoves() {
        launch()
        square("g1").press(forDuration: 0.05, thenDragTo: square("f3"))
        XCTAssertEqual(square("f3").label, "f3, white knight")
    }

    func testAWrongDragPutsThePieceBack() {
        launch()
        square("g1").press(forDuration: 0.05, thenDragTo: square("g4"))
        XCTAssertEqual(square("g1").label, "g1, white knight")
        XCTAssertEqual(square("g4").label, "g4, empty")
    }

    func testPromotionAsksWhichPiece() {
        launch(position: "4k3/P7/8/8/8/8/8/4K3 w - - 0 1")
        move("a7", "a8")
        app.buttons["promote-knight"].tap()
        XCTAssertEqual(square("a8").label, "a8, white knight")
    }

    func testCheckmateIsAnnouncedInTheTrays() {
        launch()
        move("f2", "f3")
        move("e7", "e5")
        move("g2", "g4")
        move("d8", "h4")
        XCTAssertTrue(tray("black").label.contains("Wins by checkmate"))
        XCTAssertTrue(tray("white").label.contains("Checkmated"))
    }

    func testTurningTheBoard() {
        launch()
        XCTAssertGreaterThan(square("a1").frame.minY, square("a8").frame.minY)
        app.buttons["Turn board"].tap()
        XCTAssertLessThan(square("a1").frame.minY, square("a8").frame.minY)
    }

    func testStartingAgainAsksFirst() {
        launch()
        move("e2", "e4")
        app.buttons["start-again"].tap()
        app.buttons["confirm-start-again"].firstMatch.tap()
        expect(square("e2"), toRead: "e2, white pawn")
    }

    func testAccessibilityAudit() throws {
        launch()
        square("g1").tap()
        try audit()
    }

    func testAccessibilityAuditInDark() throws {
        XCUIDevice.shared.appearance = .dark
        launch()
        move("e2", "e4")
        move("d7", "d5")
        move("e4", "d5")
        sleep(1) // let the trays finish changing over
        XCTAssertLessThan(brightness(), 0.4, "the screen really is dark")
        try audit(dark: true)
    }

    func testThePromotionChoiceAndAFinishedGamePassTheAudit() throws {
        launch(position: "6k1/P4ppp/8/8/8/8/8/4K3 w - - 0 1")
        move("a7", "a8")
        try audit()
        app.buttons["promote-queen"].tap()
        XCTAssertTrue(tray("black").label.contains("Checkmated"))
        try audit()
    }

    func testLandscape() throws {
        launch()
        holdWide()
        move("e2", "e4")
        XCTAssertEqual(square("e4").label, "e4, white pawn")
        XCTAssertTrue(app.buttons["Turn board"].isHittable)
        XCTAssertLessThan(square("h1").frame.maxX, app.buttons["Turn board"].frame.minX, "buttons sit beside the board")
        try audit()
    }

    /// A phone lying on its side, or an open iPhone Duo.
    func testAWideScreenGivesTheBoardItsHeight() {
        launch()
        holdWide()
        let window = app.windows.firstMatch
        let board = square("h1").frame.maxX - square("a1").frame.minX
        // Half of an open Duo was 63%. A closed one is too narrow for the full height: there the board takes
        // all the width but what the column needs.
        XCTAssertGreaterThan(board, min(window.frame.height * 0.85, window.frame.width - 320),
                             "the board is \(board) of \(window.frame.size)")
        let middle = (square("a8").frame.minY + square("a1").frame.maxY) / 2
        XCTAssertEqual(middle, window.frame.midY, accuracy: 20, "the board sits in the middle")
    }

    /// The line that holds an empty tray's height is not words, so nothing should read or judge it.
    func testAnEmptyTrayHasNoBlankWords() {
        launch()
        XCTAssertTrue(tray("black").exists)
        XCTAssertFalse(app.staticTexts[" "].exists)
    }

    /// Accessibility requirement 2: at least 44 by 44 points to press, held either way.
    func testSquaresAndButtonsAreBigEnoughToPress() {
        launch()
        checkPressableSizes("upright")
        turnTheDevice()
        checkPressableSizes("turned")
    }

    private func checkPressableSizes(_ held: String) {
        for name in ["a1", "h8"] {
            let size = square(name).frame.size
            XCTAssertGreaterThanOrEqual(min(size.width, size.height), 44, "\(held): \(name) is \(size)")
        }
        for title in ["Turn board", "Copy position", "Start again"] {
            let size = app.buttons[title].frame.size
            XCTAssertGreaterThanOrEqual(min(size.width, size.height), 44, "\(held): \(title) is \(size)")
        }
    }

    /// Accessibility requirement 3: words grow, the board does not shrink for them.
    func testTheBoardKeepsItsSizeAtTheLargestText() {
        launch()
        let usual = square("a1").frame.width
        app.terminate()
        launch(textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        XCTAssertGreaterThanOrEqual(square("a1").frame.width, usual - 0.5)
    }

    func testTurningThePhoneKeepsTheChosenPiece() {
        launch()
        square("e2").tap()
        XCTAssertTrue(square("e2").isSelected)
        turnTheDevice()
        XCTAssertTrue(square("e2").isSelected)
        square("e4").tap()
        XCTAssertTrue(square("e4").label.contains("white pawn"), square("e4").label)
    }

    func testThePieceCheckShowsAPositionAndThenAsks() {
        launch()
        app.buttons["checks"].tap()
        app.buttons["Piece check"].tap()
        XCTAssertTrue(app.staticTexts["1 of 24"].waitForExistence(timeout: 5))
        let queen = app.buttons["answer-queen"]
        let asked = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in queen.isEnabled }, object: nil)
        wait(for: [asked], timeout: 8)
        XCTAssertTrue(app.staticTexts["Which piece was marked?"].exists)
        queen.tap()
        XCTAssertTrue(app.staticTexts["2 of 24"].waitForExistence(timeout: 5))
    }

    func testTheDragCheckCountsSamples() {
        launch()
        app.buttons["checks"].tap()
        app.buttons["Drag check"].tap()
        XCTAssertTrue(app.staticTexts["0 of 1000"].waitForExistence(timeout: 5))
        for _ in 0..<3 {
            square("b1").press(forDuration: 0.1, thenDragTo: square("h6"), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTAssertFalse(app.staticTexts["0 of 1000"].exists)
    }

    /// How light the whole screen is, from 0 to 1.
    private func brightness() -> CGFloat {
        let screen = XCUIScreen.main.screenshot().image.cgImage!
        var pixel = [UInt8](repeating: 0, count: 4)
        pixel.withUnsafeMutableBytes {
            let c = CGContext(data: $0.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.interpolationQuality = .medium
            c.draw(screen, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return (0.2126 * CGFloat(pixel[0]) + 0.7152 * CGFloat(pixel[1]) + 0.0722 * CGFloat(pixel[2])) / 255
    }

    /// Apple's accessibility check. The failing element is printed, which the failure itself doesn't say.
    private func audit(dark: Bool = false) throws {
        try app.performAccessibilityAudit { issue in
            // In Dark the check reports contrast with no element for the soft light on the page, even on a
            // screen with nothing on it. Only that is passed over; ContrastTests measures every word instead.
            if dark, issue.auditType == .contrast, issue.element == nil { return true }
            print("AUDIT", issue.compactDescription, issue.detailedDescription, issue.element?.debugDescription ?? "no element")
            return false
        }
    }

    func testLargestTextSize() throws {
        launch(textSize: "UICTContentSizeCategoryAccessibilityXXXL")
        XCTAssertTrue(square("a1").exists)
        let turn = app.buttons["Turn board"]
        // A swipe on the board picks up a piece, so the screen is scrolled from below it.
        for _ in 0..<3 where !turn.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.95))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3)))
        }
        XCTAssertTrue(turn.isHittable)
        try audit()
    }
}
