import Foundation
@testable import Scanning
import Testing

@Suite struct ScanModelStoreTests {
    private let folder = URL.temporaryDirectory.appending(path: "ScanModel-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func file(_ data: Data) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "download")
        try data.write(to: url)
        return url
    }

    @Test func refusesAnotherFile() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ScanModelStore(folder: folder.appending(path: "model"))
        // Too short, and then as long as it should be but altered.
        for data in [Data("not it".utf8), Data(repeating: 1, count: ScanModelFile.nano.bytes)] {
            await #expect(throws: ScanProblem.wrongFile) { try await store.install(file(data)) }
            #expect(!store.isInstalled)
        }
    }

    /// The answers of a server, without one.
    private final class PretendServer: URLProtocol {
        nonisolated(unsafe) static var answer: (status: Int, body: Data, breaks: Bool) = (200, Data(), false)
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}
        override func startLoading() {
            let (status, body, breaks) = Self.answer
            let size = ["Content-Length": String(breaks ? body.count * 2 : body.count)]
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: size)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            if breaks { client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost)) } else { client?.urlProtocolDidFinishLoading(self) }
        }
    }

    @Test func aFailedDownloadLeavesNothing() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ScanModelStore(folder: folder.appending(path: "model")), settings = URLSessionConfiguration.ephemeral
        settings.protocolClasses = [PretendServer.self]
        for answer in [(404, Data("gone".utf8), false), (200, Data("half".utf8), true)] {
            PretendServer.answer = answer
            await #expect(throws: URLError.self) { try await store.fetch(over: settings) { _ in } }
            #expect(!store.isInstalled)
        }
        PretendServer.answer = (200, Data("another file".utf8), false)
        await #expect(throws: ScanProblem.wrongFile) { try await store.fetch(over: settings) { _ in } }
        #expect(!store.isInstalled)
    }

    @Test func deletesWhatIsLeftHalfway() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let place = folder.appending(path: "model"), store = ScanModelStore(folder: place)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: place.appending(path: "half"))
        #expect(!store.isInstalled)
        try store.delete()
        #expect(!FileManager.default.fileExists(atPath: place.path))
        try store.delete() // nothing there is fine
    }

    @Test func theFileComesFromAFixedVersion() {
        #expect(ScanModelFile.nano.address.absoluteString.contains("/resolve/b1d9bbe8ec5b095c50abf0c10de1b39e40692b45/"))
        #expect(ScanModelFile.nano.address.scheme == "https")
        #expect(ScanModelFile.nano.sha256.count == 64)
    }
}
