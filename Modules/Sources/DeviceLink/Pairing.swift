import CryptoKit
import Foundation

/// Which of the two devices this is: the Mac calls, and the iPhone is called (D-055).
public enum PairingRole: Sendable, Hashable { case iphone, mac }

public enum PairingEffect: Sendable, Equatable {
    case send(Data)
    /// Six digits, for both players to compare.
    case show(code: String)
    /// Both have confirmed: trust this key, and save it on this device only.
    case trust(Data)
    /// Everything is thrown away, and the connection with it.
    case failed
}

/// Pairing with a code, for when the other device's key hasn't arrived through iCloud Keychain (data reference,
/// section 11). One device commits to a secret number first, so nobody in between can choose numbers that make
/// both screens show the same code. A plain value, told what happens and when.
public struct Pairing: Sendable {
    public static let lasts = Duration.seconds(120)

    private let role: PairingRole
    private let phone: Data
    private let mac: Data
    private let peer: Data
    private let number: Data
    /// The next step expected from the other device, or nil if none is.
    private var expected: Int?
    private var commitment = Data()
    private var started: Duration?
    private var confirmed = false
    private var peerConfirmed = false

    public private(set) var code: String?
    public private(set) var isOver = false

    /// The keys are the two of this very TLS connection, in their 65 bytes.
    public init(role: PairingRole, own: Data, peer: Data, number: Data = Pairing.randomNumber()) {
        self.role = role
        phone = role == .iphone ? own : peer
        mac = role == .iphone ? peer : own
        self.peer = peer
        self.number = number
    }

    public static func randomNumber() -> Data {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    public mutating func start(at time: Duration) -> [PairingEffect] {
        started = time
        if role == .mac {
            expected = 1
            return []
        }
        expected = 2
        return [send(1, Self.commitment(phone: phone, mac: mac, number: number))]
    }

    public mutating func receive(_ message: Data, at time: Duration) -> [PairingEffect] {
        guard !isOver else { return [] }
        guard !expire(at: time), let (step, data) = Self.read(message) else { return fail() }
        // The other device may confirm before this one does.
        if step == 4 {
            guard code != nil, !peerConfirmed, data == Self.confirmation else { return fail() }
            peerConfirmed = true
            return finish()
        }
        guard step == expected else { return fail() }
        switch (role, step) {
        case (.mac, 1):
            guard data.count == 32 else { return fail() }
            commitment = data
            expected = 3
            return [send(2, number)]
        case (.mac, 3):
            guard Self.commitment(phone: phone, mac: mac, number: data) == commitment else { return fail() }
            expected = nil
            return show(phoneNumber: data, macNumber: number)
        case (.iphone, 2):
            guard data.count == 32 else { return fail() }
            expected = nil
            return [send(3, number)] + show(phoneNumber: number, macNumber: data)
        default:
            return fail()
        }
    }

    /// The player says the codes match.
    public mutating func confirm(at time: Duration) -> [PairingEffect] {
        guard !isOver else { return [] }
        if expire(at: time) { return fail() }
        guard code != nil, !confirmed else { return [] }
        confirmed = true
        return [send(4, Self.confirmation)] + finish()
    }

    /// The player says they don't.
    public mutating func deny() -> [PairingEffect] {
        isOver ? [] : fail()
    }

    public mutating func tick(at time: Duration) -> [PairingEffect] {
        !isOver && expire(at: time) ? fail() : []
    }

    static func commitment(phone: Data, mac: Data, number: Data) -> Data {
        Data(SHA256.hash(data: Data("chess-commit-1".utf8) + phone + mac + number))
    }

    static func code(phone: Data, mac: Data, phoneNumber: Data, macNumber: Data) -> String {
        let hash = SHA256.hash(data: Data("chess-code-1".utf8) + phone + mac + phoneNumber + macNumber)
        let whole = hash.prefix(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        return String(format: "%06llu", whole % 1_000_000)
    }

    private static let confirmation = Data("confirmed".utf8)

    private func expire(at time: Duration) -> Bool {
        started.map { time - $0 >= Self.lasts } ?? true
    }

    private mutating func show(phoneNumber: Data, macNumber: Data) -> [PairingEffect] {
        let shown = Self.code(phone: phone, mac: mac, phoneNumber: phoneNumber, macNumber: macNumber)
        code = shown
        return [.show(code: shown)]
    }

    private mutating func finish() -> [PairingEffect] {
        guard confirmed, peerConfirmed else { return [] }
        isOver = true
        return [.trust(peer)]
    }

    private mutating func fail() -> [PairingEffect] {
        isOver = true
        code = nil
        return [.failed]
    }

    private func send(_ step: Int, _ data: Data) -> PairingEffect {
        let hex = data.map { String(format: "%02x", $0) }.joined()
        return .send(Data(#"{"data":"\#(hex)","k":"pair","step":\#(step)}"#.utf8))
    }

    private static func read(_ message: Data) -> (step: Int, data: Data)? {
        guard let all = (try? JSONSerialization.jsonObject(with: message)) as? [String: Any], all["k"] as? String == "pair",
              let step = all["step"] as? Int, let text = all["data"] as? String, text.utf8.count.isMultiple(of: 2),
              text.utf8.count <= 128 else { return nil }
        var data = Data()
        var rest = text[...]
        while !rest.isEmpty {
            guard rest.prefix(2).allSatisfy(\.isHexDigit), let byte = UInt8(rest.prefix(2), radix: 16) else { return nil }
            data.append(byte)
            rest = rest.dropFirst(2)
        }
        return (step, data)
    }
}
