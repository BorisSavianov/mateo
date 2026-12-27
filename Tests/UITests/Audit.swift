import XCTest

extension XCUIApplication {
    /// Apple's accessibility check on what's shown, without its known false reports.
    /// - dark: on the dark page's soft light it also reports words that a picture shows at more than 8 to 1.
    ///   ContrastTests measures every colour there instead. See BoardScreenTests too.
    /// - inAList: rows of a list leave the screen as the words grow, which it takes for words that don't.
    /// - withPictures: it takes the ivory piece on a style's square for words.
    /// - overCutRows: in the short list of moves it reports rows that are cut in half or have scrolled away, without
    ///   saying which element it means (found by asking for each). Complaints with a name still count.
    /// - inASheet: a sheet scrolls once its words are too large for it, which it takes for clipping.
    @MainActor func audit(dark: Bool = false, inAList: Bool = false, withPictures: Bool = false, inASheet: Bool = false,
                          overCutRows: Bool = false,
                          file: StaticString = #filePath, line: UInt = #line) throws {
        sleep(1) // nothing is still coming in or going out
        let bar = tabBars.firstMatch.exists ? tabBars.firstMatch.frame : .null
        let lists = scrollViews.allElementsBoundByIndex.map(\.frame)
        // On the closed Duo more words are cut by the lower edge, which it reports without saying where. It also takes
        // 43.99999999999997 points for too small. PlayTests measures those buttons itself.
        let isShort = max(frame.width, frame.height) < 700
        let styles = ["Natural", "Aggressive", "Solid", "Tricky"]
        var found: [String] = [] // all of them, so that one run shows everything
        try performAccessibilityAudit { issue in
            if dark, issue.auditType == .contrast { return true }
            if withPictures, issue.auditType == .contrast, issue.element.map({ styles.contains($0.label) }) ?? true { return true }
            // A button that can't be pressed just now is meant to be pale.
            if issue.auditType == .contrast, issue.element?.isEnabled == false { return true }
            if overCutRows, issue.element == nil, [.contrast, .elementDetection].contains(issue.auditType) { return true }
            if isShort, issue.element == nil, [.textClipped, .elementDetection, .hitRegion].contains(issue.auditType) { return true }
            if inAList, issue.auditType == .dynamicType { return true }
            if inASheet, issue.auditType == .textClipped { return true }
            // Words that scroll under the tab bar's glass are measured through it.
            if issue.auditType == .contrast, let element = issue.element, element.frame.intersects(bar) { return true }
            // So is a row cut by the edge of its list, against what covers it.
            if issue.auditType == .contrast, let frame = issue.element?.frame,
               lists.contains(where: { $0.minX <= frame.midX && frame.midX <= $0.maxX && !$0.contains(frame) }) { return true }
            found.append("\(issue.compactDescription): \(issue.element.map { "\($0.label) \($0.frame)" } ?? "no element, \(issue.detailedDescription)")")
            return true
        }
        XCTAssertEqual(found, [], file: file, line: line)
    }
}
