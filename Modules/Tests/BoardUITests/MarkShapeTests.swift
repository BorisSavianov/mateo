import ChessCore
import SwiftUI
import Testing
@testable import BoardUI

/// Accessibility requirement 6: with Differentiate Without Color, the last move and the chosen
/// square have outlines of their own, so neither is told by its colour alone.
@MainActor @Suite struct MarkShapeTests {
    let geometry = BoardGeometry(side: 400, flipped: false)
    let move = Move(from: Square("e2")!, to: Square("e4")!)

    /// Which points along the top edge of a square carry the outline's near-black, which no tint is.
    private func outlined(along square: Square, differentiate: Bool) throws -> [Bool] {
        let layer = MarksLayer(geometry: geometry, palette: BoardPalette(scheme: .light, contrast: .standard), lastMove: move,
                               selected: Square("b1")!, targets: [:], hover: nil, checked: nil, cursor: nil, differentiate: differentiate)
        let image = try #require(ImageRenderer(content: layer).cgImage)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                                 bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let frame = geometry.frame(of: square)
        return (4..<Int(frame.width) - 4).map { x in
            let at = ((Int(frame.minY) + 1) * image.width + Int(frame.minX) + x) * 4
            return pixels[at + 3] > 240 && pixels[at] < 60 && pixels[at + 1] < 60 && pixels[at + 2] < 60
        }
    }

    /// How many pale points the top right of a checked square carries inside its frame: the check sign.
    private func sign(beaten: Square?) throws -> Int {
        let king = Square("e1")!
        let layer = MarksLayer(geometry: geometry, palette: BoardPalette(scheme: .light, contrast: .standard), lastMove: nil,
                               selected: nil, targets: [:], hover: nil, checked: king, cursor: nil, beaten: beaten)
        let image = try #require(ImageRenderer(content: layer).cgImage)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                                 bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let frame = geometry.frame(of: king)
        return (Int(frame.minY) + 8..<Int(frame.minY) + 20).reduce(0) { total, y in
            total + (Int(frame.maxX) - 22..<Int(frame.maxX) - 7).count { x in
                let at = (y * image.width + x) * 4
                return pixels[at] > 230 && pixels[at + 1] > 200
            }
        }
    }

    @Test func aMatedKingHasNoCheckSign() throws {
        #expect(try sign(beaten: nil) > 0, "a king in check carries its sign")
        #expect(try sign(beaten: Square("e1")!) == 0, "a beaten king lies down, and that says it")
    }

    @Test func withoutTheSettingThereIsNoOutline() throws {
        #expect(try !outlined(along: move.to, differentiate: false).contains(true))
        #expect(try !outlined(along: Square("b1")!, differentiate: false).contains(true))
    }

    @Test func theChosenSquareGetsAnUnbrokenOutline() throws {
        #expect(try !outlined(along: Square("b1")!, differentiate: true).contains(false))
    }

    @Test(arguments: ["e2", "e4"])
    func theLastMoveGetsABrokenOutline(square: String) throws {
        let edge = try outlined(along: Square(square)!, differentiate: true)
        #expect(edge.contains(true) && edge.contains(false))
    }
}
