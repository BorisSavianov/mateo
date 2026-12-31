import Foundation
import Testing

/// Apart from the app, a module may use only ChessCore. This reads every source file, so it also
/// catches an import that happens to compile because another target built the module first.
@Suite struct ModuleBoundaryTests {
    static let modules = ["ChessCore", "GameSession", "Engines", "Review", "Training", "Storage", "DeviceLink", "BoardUI", "Scanning", "Lessons"]
    static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources")

    @Test(arguments: modules) func moduleImportsOnlyChessCore(module: String) throws {
        let folder = Self.sources.appending(path: module)
        let names = try FileManager.default.subpathsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".swift") }
        #expect(!names.isEmpty, "\(module) has no source files")
        for name in names {
            let text = try String(contentsOf: folder.appending(path: name), encoding: .utf8)
            for imported in Self.imports(in: text) where Self.modules.contains(imported) && imported != module {
                #expect(imported == "ChessCore" && module != "ChessCore", "\(module)/\(name) imports \(imported)")
            }
        }
    }

    /// Module names from lines such as `import X`, `@testable import X` and `public import struct X.Y`.
    static func imports(in text: String) -> [String] {
        let kinds: Set = ["struct", "class", "enum", "protocol", "func", "var", "let", "typealias"]
        return text.split(whereSeparator: \.isNewline).compactMap { line in
            var words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            while let first = words.first, first.hasPrefix("@") || ["public", "internal", "package", "private", "fileprivate"].contains(first) { words.removeFirst() }
            guard words.first == "import", words.count > 1 else { return nil }
            let name = kinds.contains(words[1]) && words.count > 2 ? words[2] : words[1]
            return String(name.prefix { $0.isLetter || $0.isNumber || $0 == "_" })
        }
    }
}
