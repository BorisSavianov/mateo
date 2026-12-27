import Foundation

/// Unpacks a ZIP file. Apple gives apps nothing for it, so this reads the two kinds every such file uses:
/// stored as it is, and squeezed with deflate. Anything else is refused.
enum Unzip {
    enum Problem: Error { case damaged }

    /// The most that may come out, so that a broken file can't fill the device.
    private static let limit = 200_000_000

    private struct Entry { let name: String, method: Int, packed: Int, size: Int, place: Int }

    static func unpack(_ archive: Data, into folder: URL) throws {
        let data = Data(archive) // counts from 0
        let entries = try entries(data), files = FileManager.default
        guard entries.reduce(0, { $0 + $1.size }) <= limit else { throw Problem.damaged }
        for entry in entries {
            let parts = entry.name.split(separator: "/", omittingEmptySubsequences: false)
            guard !entry.name.hasPrefix("/"), !parts.contains(".."), !entry.name.contains("\0") else { throw Problem.damaged }
        }
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        for entry in entries {
            let place = folder.appending(path: entry.name)
            if entry.name.hasSuffix("/") {
                try files.createDirectory(at: place, withIntermediateDirectories: true)
                continue
            }
            try files.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try contents(entry, data).write(to: place)
        }
    }

    /// The list at the end of the file, which says where each entry is.
    private static func entries(_ data: Data) throws -> [Entry] {
        // The end record is 22 bytes, with a comment of at most 65,535 after it.
        guard data.count >= 22 else { throw Problem.damaged }
        let first = max(0, data.count - 22 - 65_535)
        guard let end = stride(from: data.count - 22, through: first, by: -1).first(where: { (try? number(data, $0, 4)) == 0x0605_4B50 })
        else { throw Problem.damaged }
        var place = try number(data, end + 16, 4), entries: [Entry] = []
        for _ in 0..<(try number(data, end + 10, 2)) {
            guard try number(data, place, 4) == 0x0201_4B50 else { throw Problem.damaged }
            let length = try number(data, place + 28, 2)
            guard let name = String(data: try bytes(data, place + 46, length), encoding: .utf8) else { throw Problem.damaged }
            entries.append(Entry(name: name, method: try number(data, place + 10, 2), packed: try number(data, place + 20, 4),
                                 size: try number(data, place + 24, 4), place: try number(data, place + 42, 4)))
            place += 46 + length + (try number(data, place + 30, 2)) + (try number(data, place + 32, 2))
        }
        return entries
    }

    private static func contents(_ entry: Entry, _ data: Data) throws -> Data {
        guard try number(data, entry.place, 4) == 0x0403_4B50 else { throw Problem.damaged }
        let start = entry.place + 30 + (try number(data, entry.place + 26, 2)) + (try number(data, entry.place + 28, 2))
        let packed = try bytes(data, start, entry.packed)
        let contents: Data
        switch entry.method {
        case 0: contents = packed
        case 8: // Apple's "zlib" is the bare deflate that a ZIP file holds.
            guard let unpacked = try? (packed as NSData).decompressed(using: .zlib) as Data else { throw Problem.damaged }
            contents = unpacked
        default: throw Problem.damaged
        }
        guard contents.count == entry.size else { throw Problem.damaged }
        return contents
    }

    private static func bytes(_ data: Data, _ place: Int, _ count: Int) throws -> Data {
        guard place >= 0, count >= 0, place + count <= data.count else { throw Problem.damaged }
        return data.subdata(in: place..<(place + count))
    }

    /// A number with its smallest byte first.
    private static func number(_ data: Data, _ place: Int, _ count: Int) throws -> Int {
        try bytes(data, place, count).reversed().reduce(0) { $0 << 8 | Int($1) }
    }
}
