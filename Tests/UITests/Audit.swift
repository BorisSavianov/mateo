import XCTest

extension XCUIApplication {
    /// Apple's accessibility check on what's shown, without its known false reports.
    /// - dark: on the dark page's soft light it also reports words that a picture shows at more than 8 to 1.
    ///   ContrastTests measures every colour there instead. See BoardScreenTests too.
    /// - inAList: rows of a list leave the screen as the words grow, which it takes for words that don't.
    /// - withPictures: it takes the ivory piece on a style's square for words.
    /// - inASheet: a sheet scrolls once its words are too large for it, which it takes for clipping.
    @MainActor func audit(dark: Bool = false, inAList: Bool = false, withPictures: Bool = false, inASheet: Bool = false) throws {
        sleep(1) // nothing is still coming in or going out
        let bar = tabBars.firstMatch.exists ? tabBars.firstMatch.frame : .null
        try performAccessibilityAudit { issue in
            if dark, issue.auditType == .contrast { return true }
            if withPictures, issue.auditType == .contrast, issue.element == nil { return true }
            if inAList, issue.auditType == .dynamicType { return true }
            if inASheet, issue.auditType == .textClipped { return true }
            // Words that scroll under the tab bar's glass are measured through it.
            if issue.auditType == .contrast, let element = issue.element, element.frame.intersects(bar) { return true }
            print("AUDIT", issue.compactDescription, issue.detailedDescription, issue.element?.debugDescription ?? "no element")
            return false
        }
    }
}
