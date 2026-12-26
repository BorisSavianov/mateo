import CryptoKit
import Foundation

/// A record's contents. It keeps keys this app doesn't know, so that two versions of the app can share a record.
public enum JSON: Sendable, Equatable {
    case null, bool(Bool), int(Int), double(Double), string(String), array([JSON]), object([String: JSON])

    public init(_ data: Data) throws {
        self.init(any: try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed))
    }

    private init(any value: Any) {
        switch value {
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else if !CFNumberIsFloatType(number), let whole = Int(exactly: number) {
                self = .int(whole)
            } else {
                self = .double(number.doubleValue)
            }
        case let text as String: self = .string(text)
        case let list as [Any]: self = .array(list.map(JSON.init(any:)))
        case let object as [String: Any]: self = .object(object.mapValues(JSON.init(any:)))
        default: self = .null
        }
    }

    public subscript(key: String) -> JSON? {
        if case .object(let object) = self { object[key] } else { nil }
    }

    public var int: Int? { if case .int(let value) = self { value } else { nil } }
    public var string: String? { if case .string(let value) = self { value } else { nil } }
    public var bool: Bool? { if case .bool(let value) = self { value } else { nil } }
    public var array: [JSON]? { if case .array(let value) = self { value } else { nil } }

    /// The one exact way to write it (data reference, section 1). Fingerprints depend on it, so it can never change.
    public var text: String {
        var out = ""
        write(to: &out)
        return out
    }

    public var data: Data { Data(text.utf8) }

    /// The first 16 hex digits of SHA-256 over the text.
    public var fingerprint: String {
        SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    private func write(to out: inout String) {
        switch self {
        case .null: out += "null"
        case .bool(let value): out += value ? "true" : "false"
        case .int(let value): out += String(value)
        case .double(let value): out += String(value)
        case .string(let value): Self.write(value, to: &out)
        case .array(let list):
            out += "["
            for (index, value) in list.enumerated() {
                if index > 0 { out += "," }
                value.write(to: &out)
            }
            out += "]"
        case .object(let object):
            out += "{"
            for (index, entry) in object.sorted(by: { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }).enumerated() {
                if index > 0 { out += "," }
                Self.write(entry.key, to: &out)
                out += ":"
                entry.value.write(to: &out)
            }
            out += "}"
        }
    }

    private static func write(_ text: String, to out: inout String) {
        out += "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\u{8}": out += "\\b"
            case "\t": out += "\\t"
            case "\n": out += "\\n"
            case "\u{c}": out += "\\f"
            case "\r": out += "\\r"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        out += "\""
    }
}

/// When something was changed, and by which device. Stamps are ordered by time, then by device.
public struct Stamp: Sendable, Hashable, Comparable {
    public let milliseconds: Int
    public let device: String

    /// Older than any change.
    public static let never = Stamp(milliseconds: 0, device: "")

    public init(milliseconds: Int, device: String) {
        self.milliseconds = milliseconds
        self.device = device
    }

    init?(_ json: JSON?) {
        guard let parts = json?.array, parts.count == 2, let time = parts[0].int, let device = parts[1].string else { return nil }
        self.init(milliseconds: time, device: device)
    }

    var json: JSON { .array([.int(milliseconds), .string(device)]) }

    public static func < (a: Stamp, b: Stamp) -> Bool { (a.milliseconds, a.device) < (b.milliseconds, b.device) }
}
