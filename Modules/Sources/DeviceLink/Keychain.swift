import CryptoKit
import Foundation
import Security

public struct KeychainError: Error, Equatable, CustomStringConvertible {
    public let status: OSStatus
    public var description: String { SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)" }
}

/// Where the keys live. The private key never leaves this device. The public halves are Keychain items that
/// sync, so iCloud Keychain passes them between your devices and you type nothing.
public struct LinkKeychain: Sendable {
    private let own: String
    private let shared: String
    private let paired: String

    public init(service: String = "app.mateo.link") {
        own = service + ".private"
        shared = service + ".public"
        paired = service + ".paired"
    }

    /// This device's ID and key, made at the first call.
    public func device() throws -> (id: String, identity: LinkIdentity) {
        if let item = try items(own, synced: false).first { return (item.account, try LinkIdentity(privateKey: item.data)) }
        let (id, identity) = (DeviceID.random(), try LinkIdentity())
        try save(identity.privateKey, service: own, account: id, synced: false)
        return (id, identity)
    }

    /// Puts this device's public key where your other devices can find it.
    public func publish() throws {
        let device = try device()
        try publish(device.identity.publicKey, for: device.id)
    }

    public func publish(_ publicKey: Data, for id: String) throws {
        try save(publicKey, service: shared, account: id, synced: true)
    }

    /// Takes this device's public key back, so that publishing it again is a new upload.
    public func withdraw() throws {
        var item = query(shared, synced: true)
        item[kSecAttrAccount] = try device().id
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }

    /// Deletes this device's own pair, so that the next call of `device()` makes a new one. Other devices'
    /// keys stay.
    public func forget() throws {
        try withdraw()
        SecItemDelete(query(own, synced: false) as CFDictionary)
    }

    /// The IDs of every synced key this device can see, its own included. For the test's log.
    public func published() -> [String] { ((try? items(shared, synced: true)) ?? []).map(\.account).sorted() }

    /// The IDs of the other devices whose keys have arrived.
    public func peers() -> [String] { others().map(\.account).sorted() }

    /// The keys a connection is accepted from: those that came through iCloud Keychain, and those paired with a code.
    public func trusted() -> Set<Data> {
        Set(others().map(\.data) + ((try? items(paired, synced: false)) ?? []).map(\.data))
    }

    /// Keeps a key both players confirmed by its code, on this device only.
    public func trust(_ publicKey: Data) throws {
        let account = SHA256.hash(data: publicKey).map { String(format: "%02x", $0) }.joined()
        try save(publicKey, service: paired, account: account, synced: false)
    }

    public func removeAll() {
        for (service, synced) in [(own, false), (shared, true), (paired, false)] {
            SecItemDelete(query(service, synced: synced) as CFDictionary)
        }
    }

    private func others() -> [(account: String, data: Data)] {
        let mine = (try? items(own, synced: false).first?.account) ?? nil
        return (try? items(shared, synced: true).filter { $0.account != mine }) ?? []
    }

    private func query(_ service: String, synced: Bool) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword,
         kSecAttrService: service,
         kSecAttrSynchronizable: synced,
         kSecUseDataProtectionKeychain: true]
    }

    private func items(_ service: String, synced: Bool) throws -> [(account: String, data: Data)] {
        var query = query(service, synced: synced)
        query[kSecMatchLimit] = kSecMatchLimitAll
        query[kSecReturnAttributes] = true
        query[kSecReturnData] = true
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
        return (found as? [[CFString: Any]] ?? []).compactMap { item in
            guard let account = item[kSecAttrAccount] as? String, let data = item[kSecValueData] as? Data else { return nil }
            return (account, data)
        }
    }

    private func save(_ data: Data, service: String, account: String, synced: Bool) throws {
        var item = query(service, synced: synced)
        item[kSecAttrAccount] = account
        var status = SecItemUpdate(item as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            item[kSecValueData] = data
            // After the first unlock, so that a game can go on after the phone was locked.
            item[kSecAttrAccessible] = synced ? kSecAttrAccessibleAfterFirstUnlock : kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }
}
