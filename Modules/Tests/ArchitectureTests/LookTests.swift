import Foundation
import Testing

/// A screen takes its colours, faces, spacing, corners and timings from the design system.
@Suite struct LookTests {
    /// Screens not yet redesigned. A name leaves this list when its screen does.
    static let stillOld: Set<String> = [
        "AboutScreen.swift", "ActionLabel.swift", "AnalysisScreen.swift",
        "ClockScreen.swift", "LinkScreen.swift",
        "ProgressScreen.swift",
        "RatingSetting.swift",
        "RootView.swift", "ScanScreen.swift",
        "SettingsScreen.swift",
    ]

    static let app = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "App")

    static let banned: [(what: String, pattern: String)] = [
        ("a colour", #"(foregroundStyle|fill|stroke|strokeBorder|background|tint|shadow|color)\([^\n=]*\.(white|black|red|blue|green|yellow|orange|gray)(?![A-Za-z])"#),
        ("a colour", #"\bColor\s*\(|\bColor\.(?!clear(?![A-Za-z]))\w"#),
        ("a face", #"\.custom\(|\.system\(size:"#),
        ("a spacing", #"spacing:\s*[1-9]|padding\((\.\w+,\s*)?[1-9]"#),
        ("a soft shape", #"cornerRadius|\.capsule|\.shadow\(|Gradient|Material|glassEffect"#),
        // Under a hundred seconds is something seen; longer is behaviour, such as keeping the screen awake.
        ("a timing", #"duration:\s*\.?[0-9]|\.seconds\(([0-9]{1,2}|[0-9]*\.[0-9]+)\)|\.milliseconds\("#),
        ("an old name", #"\bTheme\."#),
        // A fill behind a small thing runs on into the status bar unless it's told not to.
        ("a fill that bleeds", #"\.background\((?![^\n]*ignoresSafeAreaEdges)[^\n]*(Tone\.|\.ink(?![A-Za-z])|\.paper(?![A-Za-z])|\.hot(?![A-Za-z])|\.wash(?![A-Za-z]))"#),
    ]

    @Test func screensUseTheDesignSystem() throws {
        for folder in ["Screens", "Design"] {
            let root = Self.app.appending(path: folder)
            let names = try FileManager.default.subpathsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".swift") }
            #expect(!names.isEmpty, "\(folder) has no source files")
            for name in names.sorted() {
                let faults = try Self.faults(in: String(contentsOf: root.appending(path: name), encoding: .utf8))
                if Self.stillOld.contains(name) {
                    #expect(!faults.isEmpty, "\(name) is clean: take it off the list")
                } else {
                    #expect(faults.isEmpty, "\(name): \(faults.joined(separator: "; "))")
                }
            }
        }
    }

    static func faults(in text: String) throws -> [String] {
        let patterns = try banned.map { ($0.what, try Regex($0.pattern)) }
        // Test hooks are not screens, and never ship: what stands under `#if MATEO_TEST` is passed over.
        var inHooks: [Bool] = []
        return text.split(separator: "\n", omittingEmptySubsequences: false).enumerated().flatMap { index, line -> [String] in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#if") { inHooks.append(trimmed.hasPrefix("#if MATEO_TEST")) }
            if trimmed.hasPrefix("#else"), !inHooks.isEmpty { inHooks[inHooks.count - 1] = false }
            if trimmed.hasPrefix("#endif") { _ = inHooks.popLast() }
            guard !inHooks.contains(true) else { return [] }
            return patterns.compactMap { what, pattern in line.contains(pattern) ? "line \(index + 1) has \(what)" : nil }
        }
    }
}
