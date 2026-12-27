#if os(iOS)
import AVFoundation
import Scanning
import SwiftUI

/// The iPhone's camera, for one photo of a board.
final class LiveCamera: ScanCamera {
    fileprivate let worker = CameraWorker()
    fileprivate weak var preview: CameraPreview.Layered?

    func start() async -> ScanCameraState {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined: guard await AVCaptureDevice.requestAccess(for: .video) else { return .refused }
        default: return .refused
        }
        return await worker.start() ? .ready : .missing
    }

    func stop() { worker.stop() }

    /// The preview fills its square, so the middle square of the photo is what you saw.
    func take() async throws -> ScanPicture {
        guard let picture = try await worker.take(turned: preview?.layered.connection?.videoRotationAngle ?? 90).middleSquare else { throw CameraWorker.Problem.noPicture }
        return picture
    }
}

/// Everything the camera does, on a queue of its own, because starting it takes a while.
private final class CameraWorker: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable { // all of it on `queue`
    enum Problem: Error { case noPicture }

    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "app.mateo.camera")
    private var waiting: CheckedContinuation<ScanPicture, any Error>?

    func start() async -> Bool {
        await withCheckedContinuation { done in
            queue.async { [self] in
                if session.inputs.isEmpty {
                    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                          let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output)
                    else { return done.resume(returning: false) }
                    session.beginConfiguration()
                    session.sessionPreset = .photo
                    session.addInput(input)
                    session.addOutput(output)
                    session.commitConfiguration()
                }
                session.startRunning()
                done.resume(returning: session.isRunning)
            }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
            finish(.failure(Problem.noPicture))
        }
    }

    func take(turned angle: CGFloat) async throws -> ScanPicture {
        try await withCheckedThrowingContinuation { done in
            queue.async { [self] in
                guard waiting == nil, session.isRunning, let connection = output.connection(with: .video), connection.isActive
                else { return done.resume(throwing: Problem.noPicture) }
                if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
                waiting = done
                output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let picture = photo.fileDataRepresentation().flatMap { ScanPicture($0) }
        queue.async { [self] in finish(picture.map { .success($0) } ?? .failure(error ?? Problem.noPicture)) }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor settings: AVCaptureResolvedPhotoSettings, error: (any Error)?) {
        queue.async { [self] in if let error { finish(.failure(error)) } }
    }

    private func finish(_ result: Result<ScanPicture, any Error>) {
        waiting?.resume(with: result)
        waiting = nil
    }
}

/// What the camera sees, filling its place and always upright.
struct CameraPreview: UIViewRepresentable {
    let camera: LiveCamera

    final class Layered: UIView {
        override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var layered: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        private var turning: AVCaptureDevice.RotationCoordinator?
        private var watching: NSKeyValueObservation?

        /// Follows how the iPhone is held.
        func follow() {
            guard turning == nil, let device = (layered.session?.inputs.first as? AVCaptureDeviceInput)?.device else { return }
            let turning = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: layered)
            self.turning = turning
            watching = turning.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak self] turning, _ in
                let angle = turning.videoRotationAngleForHorizonLevelPreview
                Task { @MainActor in
                    guard let connection = self?.layered.connection, connection.isVideoRotationAngleSupported(angle) else { return }
                    connection.videoRotationAngle = angle
                }
            }
        }
    }

    func makeUIView(context: Context) -> Layered {
        let view = Layered()
        view.layered.videoGravity = .resizeAspectFill
        view.layered.session = camera.worker.session
        view.follow()
        camera.preview = view
        return view
    }

    func updateUIView(_ view: Layered, context: Context) { view.follow() }
}
#endif
