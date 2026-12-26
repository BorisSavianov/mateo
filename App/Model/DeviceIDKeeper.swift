import Foundation
import Security

/// This device's ID in the Keychain, marked "this device only", so that a restored backup is noticed.
struct DeviceIDKeeper {
    enum Kept: Equatable {
        case id(String), none
        /// For example a Mac build without a developer account.
        case noKeychain
    }

    var service = "app.mateo.device"

    private var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrSynchronizable: false, kSecUseDataProtectionKeychain: true]
    }

    func read() -> Kept {
        var query = query, found: CFTypeRef?
        query[kSecReturnData] = true
        switch SecItemCopyMatching(query as CFDictionary, &found) {
        case errSecSuccess: return (found as? Data).map { .id(String(decoding: $0, as: UTF8.self)) } ?? .none
        case errSecItemNotFound: return .none
        default: return .noKeychain
        }
    }

    func keep(_ id: String) {
        guard read() != .id(id) else { return }
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData] = Data(id.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}
