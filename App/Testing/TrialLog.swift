#if MATEO_TEST
import Foundation

/// The test screen's record: one JSON line for each thing that happens, in Documents/devices.jsonl, and printed.
/// It has no device names, addresses or account details, so it can be read off either device.
@MainActor
final class TrialLog {
    static let url = URL.documentsDirectory.appending(path: "devices.jsonl")
    #if os(macOS)
    static let device = "mac"
    #else
    static let device = "phone"
    #endif

    private let file: FileHandle?

    init() {
        if !FileManager.default.fileExists(atPath: Self.url.path) {
            FileManager.default.createFile(atPath: Self.url.path, contents: nil)
        }
        file = try? FileHandle(forWritingTo: Self.url)
        _ = try? file?.seekToEnd()
    }

    func write(_ kind: String, _ fields: [String: Any] = [:]) {
        var line = fields
        line["t"] = (Date().timeIntervalSince1970 * 1000).rounded() / 1000
        line["d"] = Self.device
        line["k"] = kind
        guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
        print(String(decoding: data, as: UTF8.self))
        fflush(stdout)
        try? file?.write(contentsOf: data + Data("\n".utf8))
    }
}
#endif
