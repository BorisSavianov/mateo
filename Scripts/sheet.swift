// Lays pictures side by side on one sheet, each with its file name, so many can be looked at together.
//
//   swiftc -O Scripts/sheet.swift -o build/sheet
//   build/sheet out.png <cell height> <columns> picture.png …
import AppKit

let arguments = CommandLine.arguments
guard arguments.count > 4, let height = Double(arguments[2]), let columns = Int(arguments[3]) else {
    print("usage: sheet out.png <cell height> <columns> picture.png …")
    exit(2)
}

let pictures: [(name: String, image: CGImage)] = arguments.dropFirst(4).compactMap { path in
    let url = URL(filePath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
    return (url.deletingPathExtension().lastPathComponent, image)
}
guard !pictures.isEmpty else { exit(1) }

let gap = 16.0, label = 26.0
let widths = pictures.map { Double($0.image.width) * height / Double($0.image.height) }
let cell = widths.max()!
let used = min(columns, pictures.count), rows = (pictures.count + used - 1) / used
let size = CGSize(width: Double(used) * (cell + gap) + gap, height: Double(rows) * (height + label + gap) + gap)

let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
context.fill(CGRect(origin: .zero, size: size))
context.interpolationQuality = .high
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

for (index, picture) in pictures.enumerated() {
    let x = gap + Double(index % used) * (cell + gap)
    let top = gap + Double(index / used) * (height + label + gap)
    let y = size.height - top - label - height
    context.draw(picture.image, in: CGRect(x: x, y: y, width: widths[index], height: height))
    (picture.name as NSString).draw(at: CGPoint(x: x, y: y + height + 5),
                                    withAttributes: [.font: NSFont.boldSystemFont(ofSize: 15), .foregroundColor: NSColor.white])
}

let file = CGImageDestinationCreateWithURL(URL(filePath: arguments[1]) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(file, context.makeImage()!, nil)
precondition(CGImageDestinationFinalize(file))
