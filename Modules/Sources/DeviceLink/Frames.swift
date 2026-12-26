import Foundation

public enum LinkError: Error, Equatable {
    case tooLarge
    case noIdentity
}

/// Each message is its length, four bytes with the highest first, and then its bytes.
enum Frames {
    static let limit = 256 * 1024

    static func frame(_ message: Data) throws -> Data {
        guard message.count <= limit else { throw LinkError.tooLarge }
        return withUnsafeBytes(of: UInt32(message.count).bigEndian) { Data($0) } + message
    }

    /// Puts the messages together again, however the bytes arrive.
    struct Reader {
        private var buffer = Data()

        mutating func read(_ chunk: Data) throws -> [Data] {
            buffer.append(chunk)
            var messages: [Data] = []
            while buffer.count >= 4 {
                let length = buffer.prefix(4).reduce(0) { $0 << 8 | Int($1) }
                guard length <= limit else { throw LinkError.tooLarge } // before any of it is kept
                guard buffer.count >= 4 + length else { break }
                messages.append(Data(buffer.dropFirst(4).prefix(length)))
                buffer = Data(buffer.dropFirst(4 + length))
            }
            return messages
        }
    }
}
