import Foundation
@testable import Scanning
import Testing

@Suite struct UnzipTests {
    private static func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: #require(Bundle.module.url(forResource: name, withExtension: "zip", subdirectory: "Fixtures")))
    }

    private static func folder() -> URL { .temporaryDirectory.appending(path: "Unzip-\(UUID().uuidString)", directoryHint: .isDirectory) }

    @Test func unpacksStoredAndSqueezedFiles() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try Unzip.unpack(Self.fixture("good"), into: folder)
        #expect(try String(contentsOf: folder.appending(path: "box/a.txt"), encoding: .utf8) == "stored")
        #expect(try String(contentsOf: folder.appending(path: "box/deep/b.txt"), encoding: .utf8) == String(repeating: "squeezed ", count: 5000))
        #expect(try Data(contentsOf: folder.appending(path: "box/empty")).isEmpty)
    }

    @Test func writesNothingOutsideItsFolder() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: Unzip.Problem.self) { try Unzip.unpack(Self.fixture("outside"), into: folder) }
        #expect(!FileManager.default.fileExists(atPath: folder.deletingLastPathComponent().appending(path: "outside.txt").path))
    }

    @Test func refusesWhatIsCutOffOrNoArchive() throws {
        let whole = try Self.fixture("good"), folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        for length in stride(from: 0, to: whole.count, by: 7) {
            #expect(throws: Unzip.Problem.self) { try Unzip.unpack(whole.prefix(length), into: folder) }
        }
        #expect(throws: Unzip.Problem.self) { try Unzip.unpack(Data(repeating: 7, count: 4000), into: folder) }
    }

    /// Whatever is changed in it, it says so or unpacks something. It never crashes.
    @Test func survivesAnyDamage() throws {
        let whole = try Self.fixture("good"), folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        for place in whole.indices {
            for value: UInt8 in [0, 0xFF] {
                var damaged = whole
                damaged[place] = value
                _ = try? Unzip.unpack(damaged, into: folder)
            }
        }
    }
}
