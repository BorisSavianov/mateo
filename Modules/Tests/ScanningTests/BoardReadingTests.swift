import ChessCore
import CoreGraphics
import Foundation
@testable import Scanning
import Testing

@Suite struct BoardReadingTests {
    /// Scores in which each square is sure of the letter given for it, from a8 to h1.
    private static func scores(_ letters: String, sure: Float = 12) -> [Float] {
        let classes = Array(".PNBRQKpnbrqk")
        return letters.filter { $0 != "/" }.flatMap { letter in classes.map { $0 == letter ? sure : 0 } }
    }

    private static let start = "rnbqkbnr/pppppppp/......../......../......../......../PPPPPPPP/RNBQKBNR"

    @Test func readsTheSquaresFromTheTopLeft() throws {
        let board = try #require(BoardReading(scores: Self.scores(Self.start)))
        #expect(board.pieces.count == 32)
        #expect(board.pieces[Square("a8")!] == Piece(side: .black, kind: .rook))
        #expect(board.pieces[Square("e1")!] == Piece(side: .white, kind: .king))
        #expect(board.pieces[Square("d8")!] == Piece(side: .black, kind: .queen))
        #expect(board.pieces[Square("e4")!] == nil)
        #expect(board.doubtful.isEmpty)
    }

    @Test func marksTheSquaresItIsUnsureOf() throws {
        var scores = Self.scores(Self.start)
        // e2 could as well be a bishop.
        let e2 = (6 * 8 + 4) * 13
        scores[e2 + 3] = scores[e2 + 1] - 0.5
        let board = try #require(BoardReading(scores: scores))
        #expect(board.doubtful == [Square("e2")!])
        #expect(board.pieces[Square("e2")!]?.kind == .pawn)
    }

    @Test func anEmptyOrBlurredPictureIsNoBoard() {
        #expect(BoardReading(scores: Self.scores(String(repeating: ".", count: 64))) == nil)
        #expect(BoardReading(scores: Self.scores(Self.start, sure: 0.5)) == nil)
        #expect(BoardReading(scores: []) == nil)
        #expect(BoardReading(scores: Array(repeating: .nan, count: 832)) == nil)
        // Two kings are a position.
        #expect(BoardReading(scores: Self.scores("k......./......../......../......../......../......../......../.......K")) != nil)
    }

    @Test func turnsThePositionAQuarterAtATime() throws {
        let first = try #require(BoardReading(scores: Self.scores(Self.start))), once = first.turned
        #expect(once.pieces[Square("h8")!] == Piece(side: .black, kind: .rook)) // from a8
        #expect(once.pieces[Square("a8")!] == Piece(side: .white, kind: .rook)) // from a1
        #expect(once.turned.pieces[Square("d8")!] == Piece(side: .white, kind: .king))
        #expect(once.turned.turned.turned == first)
    }

    @Test func takesTheMiddleSquare() throws {
        let context = try #require(CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill([CGRect(x: 50, y: 0, width: 300, height: 300)])
        let image = try #require(context.makeImage()), square = try #require(ScanPicture(image).middleSquare)
        #expect(square.image.width == 300 && square.image.height == 300)
        // White to its edges: nothing of the black sides is left.
        let input = try #require(BoardScanner.input(square.image)), white: Float = (1 - 0.485) / 0.229
        #expect(abs(input[384 * 190 + 2] - white) < 0.05 && abs(input[384 * 190 + 381] - white) < 0.05)
    }

    @Test func thePictureGoesInAsTheModelWantsIt() throws {
        // The left half red, the right half white.
        let context = try #require(CGContext(data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill([CGRect(x: 0, y: 0, width: 40, height: 40)])
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill([CGRect(x: 0, y: 0, width: 20, height: 40)])
        let image = try #require(context.makeImage()), input = try #require(BoardScanner.input(image))
        #expect(input.count == 3 * 384 * 384)
        let size = 384 * 384, left = 384 * 200 + 50, right = 384 * 200 + 330
        #expect(abs(input[left] - (1 - 0.485) / 0.229) < 0.01)
        #expect(abs(input[size + left] - (0 - 0.456) / 0.224) < 0.01)
        #expect(abs(input[size + right] - (1 - 0.456) / 0.224) < 0.01)
        #expect(abs(input[2 * size + right] - (1 - 0.406) / 0.225) < 0.01)
    }
}

/// The real model, if it has been fetched (Scripts/fetch-dependencies.sh --scanning). It isn't part of the project.
@Suite struct RealScanModelTests {
    static let archive = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Vendor/downloads/cq-nano-384-v6-coreml-fp16-r1.mlpackage.zip")

    @Test(.enabled(if: FileManager.default.fileExists(atPath: archive.path))) func installsReadsAndIsDeleted() async throws {
        let folder = URL.temporaryDirectory.appending(path: "RealScan-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ScanModelStore(folder: folder)
        try await store.install(Self.archive)
        #expect(store.isInstalled)
        let picture = try #require(Bundle.module.url(forResource: "board", withExtension: "png", subdirectory: "Fixtures"))
        let scanner = try await BoardScanner(store: store)
        let photo = try #require(ScanPicture(contentsOf: picture)), reading = try await scanner.read(photo.image)
        let board = try #require(reading)
        // Mateo's own drawing of the Italian Game. Its bishops aren't ones the model knows, so a few may be wrong.
        let wanted = try Position(fen: "r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4")
        let wrong = Square.all.filter { board.pieces[$0] != wanted.piece(on: $0) }
        #expect(wrong.count <= 3, "\(wrong.map(\.name))")
        try store.delete()
        #expect(!store.isInstalled)
        // The same through a download.
        let here = ScanModelFile(address: Self.archive, bytes: ScanModelFile.nano.bytes, sha256: ScanModelFile.nano.sha256, license: ScanModelFile.nano.license)
        try await store.fetch(here) { _ in }
        #expect(store.isInstalled)
    }
}
