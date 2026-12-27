import ChessCore
import CoreGraphics
import Foundation
import Observation
import Scanning

enum ScanCameraState { case ready, refused, missing }

/// The camera, or a test's.
@MainActor protocol ScanCamera: AnyObject {
    /// Asks for permission the first time.
    func start() async -> ScanCameraState
    func stop()
    /// What the square on the screen shows.
    func take() async throws -> ScanPicture
}

/// What scanning needs apart from the camera. Tests bring their own.
@MainActor struct ScanTools {
    var isInstalled: () -> Bool
    var fetch: (_ progress: @escaping @Sendable (Double) -> Void) async throws -> Void
    var read: (ScanPicture) async throws -> BoardReading?
    /// Gets the model ready while you line up the board, so that the first photo isn't slow.
    var prepare: () -> Void = {}

    static func live(_ store: ScanModelStore) -> ScanTools {
        var loading: Task<BoardScanner, any Error>?
        func scanner() -> Task<BoardScanner, any Error> {
            if let loading { return loading }
            let task = Task {
                let scanner = try await BoardScanner(store: store)
                try await scanner.warmUp()
                return scanner
            }
            loading = task
            return task
        }
        return ScanTools(isInstalled: { store.isInstalled }, fetch: { try await store.fetch(progress: $0) }, read: { picture in
            do {
                return try await scanner().value.read(picture.image)
            } catch {
                loading = nil // the next photo tries again
                throw error
            }
        }, prepare: { _ = scanner() })
    }
}

/// From the first question to the position on the board (D-029).
@MainActor
@Observable
final class ScanModel: Identifiable {
    enum Stage: Equatable {
        case starting
        /// The model isn't on this device yet.
        case offer
        case downloading(Double)
        case stopped
        case camera
        case reading
        case noBoard
        /// You don't let the app use the camera.
        case refused
        case broken
    }

    private(set) var stage = Stage.starting
    /// The position to correct, and then the analysis board.
    private(set) var board: AnalysisModel?
    @ObservationIgnored let camera: any ScanCamera
    @ObservationIgnored private let tools: ScanTools
    @ObservationIgnored private var fetching: Task<Void, Never>?
    @ObservationIgnored private var closed = false

    init(tools: ScanTools, camera: any ScanCamera) {
        self.tools = tools
        self.camera = camera
    }

    func open() async {
        guard stage == .starting else { return }
        if tools.isInstalled() { await film() } else { stage = .offer }
    }

    func download() {
        guard stage == .offer || stage == .stopped else { return }
        stage = .downloading(0)
        let report: @Sendable (Double) -> Void = { [weak self] share in Task { @MainActor in self?.arrived(share) } }
        fetching = Task {
            do {
                try await tools.fetch(report)
                guard !Task.isCancelled else { return }
                stage = .starting
                await film()
            } catch {
                if !Task.isCancelled { stage = .stopped }
            }
        }
    }

    private func arrived(_ share: Double) {
        if case .downloading(let before) = stage, share > before { stage = .downloading(share) }
    }

    private func film() async {
        let state = await camera.start()
        guard !closed, board == nil else { return camera.stop() }
        switch state {
        case .ready:
            stage = .camera
            tools.prepare()
        case .refused: stage = .refused
        case .missing: stage = .broken
        }
    }

    func take() async {
        guard stage == .camera || stage == .noBoard else { return }
        stage = .reading
        do {
            let photo = try await camera.take(), reading = try await tools.read(photo)
            guard !closed, board == nil else { return } // or you chose to set it up by hand meanwhile
            guard let reading else { return stage = .noBoard }
            camera.stop()
            let board = AnalysisModel()
            board.setup = Setup(scanned: reading, photo: photo)
            self.board = board
        } catch {
            if !closed, board == nil { stage = .broken }
        }
    }

    /// Another photo, or another try with the camera.
    func again() async {
        board = nil
        stage = .starting
        await open()
    }

    func setUpByHand() {
        camera.stop()
        let board = AnalysisModel()
        board.beginSetup()
        self.board = board
    }

    func close() {
        closed = true
        fetching?.cancel()
        camera.stop()
    }
}
