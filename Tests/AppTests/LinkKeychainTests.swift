#if os(iOS)
import DeviceLink
import Foundation
import Testing

/// The keys in the simulator's Keychain. Whether iCloud carries them to the other device only two real devices show.
@Suite struct LinkKeychainTests {
    private let keys = LinkKeychain(service: "app.mateo.test.\(UUID().uuidString)")

    @Test func thisDevicesKeyAndIDStayTheSame() throws {
        defer { keys.removeAll() }
        let first = try keys.device(), second = try keys.device()
        #expect(first.id == second.id && first.id.count == 8)
        #expect(first.identity.publicKey == second.identity.publicKey)
    }

    @Test func onlyOtherDevicesKeysAreTrusted() throws {
        defer { keys.removeAll() }
        let own = try keys.device()
        try keys.publish()
        #expect(keys.trusted().isEmpty)
        let other = try LinkIdentity()
        try keys.publish(other.publicKey, for: "abcdefgh") // as iCloud Keychain would bring it
        #expect(keys.trusted() == [other.publicKey])
        #expect(keys.peers() == ["abcdefgh"])
        #expect(keys.published() == [own.id, "abcdefgh"].sorted())
        #expect(!keys.trusted().contains(own.identity.publicKey))
    }

    @Test func aWithdrawnKeyIsGoneFromTheSyncedOnes() throws {
        defer { keys.removeAll() }
        let own = try keys.device()
        try keys.publish()
        try keys.publish(try LinkIdentity().publicKey, for: "abcdefgh")
        try keys.withdraw()
        #expect(keys.published() == ["abcdefgh"])
        try keys.publish()
        #expect(keys.published() == [own.id, "abcdefgh"].sorted())
    }

    @Test func forgettingThisDeviceMakesANewIDAndKeyAndKeepsTheOthers() throws {
        defer { keys.removeAll() }
        let old = try keys.device()
        try keys.publish()
        try keys.publish(try LinkIdentity().publicKey, for: "abcdefgh")
        try keys.forget()
        #expect(keys.published() == ["abcdefgh"])
        let new = try keys.device()
        #expect(new.id != old.id)
        #expect(new.identity.publicKey != old.identity.publicKey)
    }

    @Test func publishingAgainReplacesTheKey() throws {
        defer { keys.removeAll() }
        let (old, new) = (try LinkIdentity(), try LinkIdentity())
        try keys.publish(old.publicKey, for: "abcdefgh")
        try keys.publish(new.publicKey, for: "abcdefgh")
        #expect(keys.trusted() == [new.publicKey])
    }
}
#endif
