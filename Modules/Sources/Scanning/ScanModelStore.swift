import CoreML
import CryptoKit
import Foundation

public enum ScanProblem: Error, Equatable {
    /// What was downloaded isn't the file the app was made for.
    case wrongFile
    /// The model is missing or can't be opened. It can be downloaded again.
    case noModel
}

/// The model that reads a board from a photo: ChessQ V6 Nano. Its licence allows no commercial use, so it is
/// never part of the app (D-029). You download it from its author's page, at a fixed version.
public struct ScanModelFile: Sendable {
    public let address: URL
    public let bytes: Int
    public let sha256: String
    public let license: URL

    public static let nano = ScanModelFile(
        address: URL(string: "https://huggingface.co/joelseytre/chessq-lite/resolve/b1d9bbe8ec5b095c50abf0c10de1b39e40692b45/cq-nano-384-v6-coreml-fp16-r1.mlpackage.zip")!,
        bytes: 23_339_061,
        sha256: "7bd7f82aa8d62eecec9b37d2f45005f6ed17893ee5b9420836dca714ae4213dd",
        license: URL(string: "https://polyformproject.org/licenses/noncommercial/1.0.0")!
    )
}

/// Where the model is kept on this device, prepared for it. It isn't backed up, because it can be downloaded again.
public struct ScanModelStore: Sendable {
    let folder: URL
    private var model: URL { folder.appending(path: "Board.mlmodelc", directoryHint: .isDirectory) }

    public init(folder: URL) { self.folder = folder }

    public var isInstalled: Bool { FileManager.default.fileExists(atPath: model.appending(path: "coremldata.bin").path) }

    /// Downloads the model and installs it. It stops when the task is cancelled, and leaves nothing behind.
    @concurrent public func fetch(_ file: ScanModelFile = .nano, over settings: URLSessionConfiguration = .ephemeral,
                                  progress: @escaping @Sendable (Double) -> Void) async throws {
        settings.httpCookieStorage = nil
        settings.waitsForConnectivity = false
        let session = URLSession(configuration: settings)
        defer { session.finishTasksAndInvalidate() }
        let watcher = Watcher(progress)
        let (download, response) = try await session.download(from: file.address, delegate: watcher)
        defer { try? FileManager.default.removeItem(at: download) }
        if let answer = response as? HTTPURLResponse, answer.statusCode != 200 { throw URLError(.badServerResponse) }
        try Task.checkCancellation()
        try await install(download, file: file)
    }

    /// Reports how far the download is.
    private final class Watcher: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let report: @Sendable (Double) -> Void
        private var watching: NSKeyValueObservation? // set once, before the task begins

        init(_ report: @escaping @Sendable (Double) -> Void) { self.report = report }

        func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
            watching = task.progress.observe(\.fractionCompleted) { [report] progress, _ in report(progress.fractionCompleted) }
        }
    }

    /// Checks the downloaded file, unpacks it and prepares it for this device. It is there completely or not at all.
    @concurrent public func install(_ archive: URL, file: ScanModelFile = .nano) async throws {
        guard let data = try? Data(contentsOf: archive, options: .mappedIfSafe), data.count == file.bytes,
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == file.sha256 else { throw ScanProblem.wrongFile }
        let files = FileManager.default
        let work = files.temporaryDirectory.appending(path: "Scanning-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? files.removeItem(at: work) }
        try Unzip.unpack(data, into: work)
        guard let package = try files.contentsOfDirectory(at: work, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "mlpackage" })
        else { throw ScanProblem.wrongFile }
        let compiled = try await MLModel.compileModel(at: package)
        defer { try? files.removeItem(at: compiled) }
        try delete()
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try files.moveItem(at: compiled, to: model)
        var place = folder, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try place.setResourceValues(values)
    }

    public func delete() throws {
        if FileManager.default.fileExists(atPath: folder.path) { try FileManager.default.removeItem(at: folder) }
    }

    func load() async throws -> MLModel {
        guard isInstalled else { throw ScanProblem.noModel }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndGPU // the ones its author checked
        do { return try await MLModel.load(contentsOf: model, configuration: configuration) } catch { throw ScanProblem.noModel }
    }
}
