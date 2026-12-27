import CoreGraphics
import CoreML
import Foundation
import ImageIO

/// A photo the right way up.
public struct ScanPicture: Equatable, @unchecked Sendable { // a CGImage never changes
    public let image: CGImage

    /// The larger side is at most `longest`, which is more than the model can use.
    public init?(contentsOf url: URL, longest: Int = 2048) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        self.init(source, longest)
    }

    public init?(_ data: Data, longest: Int = 2048) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        self.init(source, longest)
    }

    private init?(_ source: CGImageSource, _ longest: Int) {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceThumbnailMaxPixelSize: longest] as [CFString: Any]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        self.image = image
    }

    public init(_ image: CGImage) { self.image = image }

    public static func == (a: ScanPicture, b: ScanPicture) -> Bool { a.image === b.image }

    /// The largest square in its middle.
    public var middleSquare: ScanPicture? {
        let width = CGFloat(image.width), height = CGFloat(image.height), side = min(width, height)
        return cropped(to: CGRect(x: (1 - side / width) / 2, y: (1 - side / height) / 2, width: side / width, height: side / height))
    }

    /// The part inside `frame`, which is given in shares of the width and height, from the top left.
    public func cropped(to frame: CGRect) -> ScanPicture? {
        let size = CGSize(width: image.width, height: image.height)
        let part = CGRect(x: frame.minX * size.width, y: frame.minY * size.height, width: frame.width * size.width, height: frame.height * size.height)
            .integral.intersection(CGRect(origin: .zero, size: size))
        guard part.width >= 1, part.height >= 1 else { return nil }
        return image.cropping(to: part).map { ScanPicture($0) }
    }
}

/// Reads a position from a picture of a board. The picture stays on the device.
public actor BoardScanner {
    static let side = 384
    private let model: MLModel

    public init(store: ScanModelStore) async throws { model = try await store.load() }

    /// The first reading takes longer, so this does one with an empty picture.
    public func warmUp() throws {
        guard let context = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue), let image = context.makeImage() else { return }
        _ = try read(image)
    }

    /// The position, or nil if there's no board in the picture. It should show the board and little else.
    public func read(_ image: CGImage) throws -> BoardReading? {
        guard let input = Self.input(image) else { return nil }
        let array = MLShapedArray<Float>(scalars: input, shape: [1, 3, Self.side, Self.side])
        let features = try MLDictionaryFeatureProvider(dictionary: ["image": MLMultiArray(array)])
        guard let scores = try model.prediction(from: features).featureValue(for: "logits")?.multiArrayValue else { throw ScanProblem.noModel }
        return BoardReading(scores: MLShapedArray<Float>(converting: scores).scalars)
    }

    /// Red, then green, then blue, each shifted and scaled as the model was taught.
    static func input(_ image: CGImage) -> [Float]? {
        let count = side * side
        var pixels = [UInt8](repeating: 0, count: count * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }
        let middle: [Float] = [0.485, 0.456, 0.406], spread: [Float] = [0.229, 0.224, 0.225]
        var input = [Float](repeating: 0, count: count * 3)
        for color in 0..<3 {
            for index in 0..<count { input[color * count + index] = (Float(pixels[index * 4 + color]) / 255 - middle[color]) / spread[color] }
        }
        return input
    }
}
