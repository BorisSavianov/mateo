import ChessCore
import CoreTransferable
import Foundation
import Observation
import Storage
import UniformTypeIdentifiers

/// A PGN file on its way out of the app.
struct PGNDocument: Transferable {
    // Declared in project.yml.
    static let type = UTType(importedAs: "com.apple.chess.pgn", conformingTo: .utf8PlainText)
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: type) { $0.data }
    }
}

/// Importing and exporting, with how far it has come. Both can be stopped.
@MainActor
@Observable
final class TransferModel {
    enum Step: Equatable {
        case idle
        case importing(Double)
        case imported(ImportSummary)
        case exporting(Double)
        case failed(String)
    }

    private(set) var step = Step.idle
    /// The finished file, until it has been saved somewhere.
    private(set) var file: PGNDocument?
    /// Goes up whenever the games have changed.
    private(set) var changes = 0
    @ObservationIgnored private var task: Task<Void, Never>?

    var isBusy: Bool { step != .idle }

    /// Reads the file the user chose.
    func importFile(_ url: URL, into database: GameDatabase, names: OpeningNames?) {
        run(.importing(0)) {
            let data = try await Self.read(url)
            try await self.importData(data, into: database, names: names)
        }
    }

    func importText(_ text: String, into database: GameDatabase, names: OpeningNames?) {
        run(.importing(0)) { try await self.importData(Data(text.utf8), into: database, names: names) }
    }

    func export(_ ids: [String]?, from database: GameDatabase) {
        run(.exporting(0)) {
            let export = try await database.exportPGN(ids) { done in
                Task { @MainActor in self.advance(to: done) }
            }
            try Task.checkCancellation()
            self.step = .idle
            self.file = PGNDocument(data: export.data)
        }
    }

    /// Stops what is going on. An import keeps the games it has added.
    func stop() { task?.cancel() }

    func close() {
        task?.cancel()
        task = nil
        step = .idle
    }

    func fileSaved() { file = nil }

    /// The answer to "Which player are you?". nil is neither.
    func choose(_ player: ImportedName?, in database: GameDatabase, names: OpeningNames?) async {
        guard case .imported(var summary) = step else { return }
        summary.players = []
        step = .imported(summary)
        guard let player else { return }
        do {
            try await database.setName(player.name, on: player.sites, isYou: true)
            changes += 1
        } catch {
            step = .failed(GameWording.saving(error as? DatabaseProblem ?? .other("\(error)")))
        }
    }

    private func run(_ first: Step, _ work: @escaping @MainActor () async throws -> Void) {
        task?.cancel()
        step = first
        task = Task {
            do {
                try await work()
            } catch is CancellationError {
                step = .idle
            } catch PGN.ReadError.fileTooLarge {
                step = .failed(String(localized: "This file is over 50 MB."))
            } catch {
                step = Task.isCancelled ? .idle : .failed(String(localized: "The file couldn't be read."))
            }
        }
    }

    private func importData(_ data: Data, into database: GameDatabase, names: OpeningNames?) async throws {
        let summary = try await database.importGames(data) { done in
            Task { @MainActor in self.advance(to: done) }
        }
        step = .imported(summary)
        changes += 1
        if let names {
            // The names fill in behind the summary, also when the import itself was stopped.
            Task {
                try? await database.nameOpenings(names)
                changes += 1
            }
        }
    }

    /// Progress can arrive after the work has ended, and must not bring its step back.
    private func advance(to done: Double) {
        switch step {
        case .importing(let before): step = .importing(max(before, done))
        case .exporting(let before): step = .exporting(max(before, done))
        default: break
        }
    }

    /// Off the main thread: a file can be large, or still in the cloud.
    @concurrent
    private static func read(_ url: URL) async throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        if let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > PGN.maxFileBytes { throw PGN.ReadError.fileTooLarge }
        return try Data(contentsOf: url)
    }
}
