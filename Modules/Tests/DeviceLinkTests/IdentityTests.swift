import CryptoKit
import Foundation
import Security
import Testing
@testable import DeviceLink

/// Each device has a P-256 key. TLS needs a certificate around it, which Apple gives no way to make.
@Suite struct IdentityTests {
    @Test func theCertificateCarriesTheDevicesKey() throws {
        let identity = try LinkIdentity()
        #expect(identity.publicKey.count == 65)
        let der = try LinkIdentity.certificate(for: identity.key)
        let certificate = try #require(SecCertificateCreateWithData(nil, der as CFData))
        let key = try #require(SecCertificateCopyKey(certificate))
        #expect(SecKeyCopyExternalRepresentation(key, nil) as Data? == identity.publicKey)
    }

    @Test func aStoredKeyGivesTheSameIdentityAgain() throws {
        let identity = try LinkIdentity()
        #expect(try LinkIdentity(privateKey: identity.privateKey).publicKey == identity.publicKey)
    }

    @Test func aDeviceIDIsEightCharactersFromTheReferencesAlphabet() {
        let ids = (0..<200).map { _ in DeviceID.random() }
        #expect(ids.allSatisfy { $0.count == 8 && $0.allSatisfy("abcdefghijklmnopqrstuvwxyz234567".contains) })
        #expect(Set(ids).count == 200)
    }
}
