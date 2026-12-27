#if MATEO_TEST
import ChessCore
import CoreGraphics
import Foundation
import Scanning

/// Scanning without a camera or the internet. The first part of `script` is what is missing: offer, stopped, refused or nothing.
/// `empty` finds no board in the photo. Otherwise it finds the Italian Game, unsure of one square.
final class PretendCamera: ScanCamera {
    let script: String
    init(script: String) { self.script = script }

    func start() async -> ScanCameraState { script == "refused" ? .refused : .ready }
    func stop() {}
    func take() async throws -> ScanPicture {
        let context = CGContext(data: nil, width: 80, height: 80, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        for index in 0..<64 {
            context.setFillColor(gray: (index / 8 + index % 8).isMultiple(of: 2) ? 0.35 : 0.85, alpha: 1)
            context.fill([CGRect(x: index % 8 * 10, y: index / 8 * 10, width: 10, height: 10)])
        }
        return ScanPicture(context.makeImage()!)
    }

    var tools: ScanTools {
        var installed = !["offer", "stopped"].contains(script)
        return ScanTools(isInstalled: { installed }, fetch: { [script] progress in
            progress(0.4)
            try await Task.sleep(for: .milliseconds(300))
            if script == "stopped" { throw URLError(.networkConnectionLost) }
            installed = true
        }, read: { [script] _ in
            guard script != "empty" else { return nil }
            let position = try Position(fen: "r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4")
            let pieces = Dictionary(uniqueKeysWithValues: Square.all.compactMap { square in position.piece(on: square).map { (square, $0) } })
            return BoardReading(pieces: pieces, doubtful: [Square("c5")!])
        })
    }
}
#endif
