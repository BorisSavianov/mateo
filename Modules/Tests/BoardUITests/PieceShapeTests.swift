import ChessCore
import SwiftUI
import Testing
@testable import BoardUI

/// All six kinds must be told apart at a glance on a 44-point square.
@Suite struct PieceShapeTests {
    @MainActor @Test func aTakenPieceIsDrawnInTheColourOfTheWordsBesideIt() throws {
        let mark = PieceMark(.knight).foregroundStyle(Color(.sRGB, red: 1, green: 0, blue: 0)).frame(width: 40, height: 40)
        let image = try #require(ImageRenderer(content: mark).cgImage)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                                 bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let solid = stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0 + 3] == 255 }
        #expect(solid.count > 200)
        #expect(solid.allSatisfy { pixels[$0] > 240 && pixels[$0 + 1] < 40 && pixels[$0 + 2] < 40 })
    }

    /// Which of the pixels of a 44-pixel square the piece covers.
    static func silhouette(_ kind: PieceKind, mirrored: Bool = false) throws -> [Bool] {
        let side = 44
        var pixels = [UInt8](repeating: 0, count: side * side)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                                 bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            if mirrored { context.translateBy(x: CGFloat(side), y: 0); context.scaleBy(x: -1, y: 1) }
            context.scaleBy(x: CGFloat(side) / 100, y: CGFloat(side) / 100)
            context.setFillColor(gray: 1, alpha: 1)
            for part in PieceShapes.figure(kind).body {
                context.addPath(part.cgPath)
                context.fillPath()
            }
        }
        return pixels.map { $0 > 127 }
    }

    static func difference(_ a: [Bool], _ b: [Bool]) -> Double {
        let either = zip(a, b).filter { $0 || $1 }.count
        return Double(zip(a, b).filter { $0 != $1 }.count) / Double(max(either, 1))
    }

    static func bounds(_ kind: PieceKind) -> CGRect {
        PieceShapes.figure(kind).body.reduce(.null) { $0.union($1.boundingRect) }
    }

    @Test(arguments: PieceKind.allCases) func everyPieceFitsItsSquareAndStandsOnTheSameLine(kind: PieceKind) {
        let box = Self.bounds(kind)
        #expect(box.minX >= 6 && box.maxX <= 94 && box.minY >= 6, "\(box)")
        #expect(abs(box.maxY - PieceShapes.baseline) < 0.5, "\(box)")
    }

    @Test func thePawnIsShortestAndTheKingTallest() {
        let heights = PieceKind.allCases.map { ($0, Self.bounds($0).height) }
        #expect(heights.min { $0.1 < $1.1 }?.0 == .pawn)
        #expect(heights.max { $0.1 < $1.1 }?.0 == .king)
    }

    @Test(arguments: PieceKind.allCases) func onlyTheKnightIsLopsided(kind: PieceKind) throws {
        let found = try Self.difference(Self.silhouette(kind), Self.silhouette(kind, mirrored: true))
        #expect(kind == .knight ? found > 0.25 : found < 0.06, "\(kind): \(found)")
    }

    @Test func noTwoKindsLookAlike() throws {
        let kinds = PieceKind.allCases
        for (index, first) in kinds.enumerated() {
            for second in kinds.dropFirst(index + 1) {
                let found = try Self.difference(Self.silhouette(first), Self.silhouette(second))
                #expect(found > 0.18, "\(first) and \(second): \(found)")
            }
        }
    }
}
