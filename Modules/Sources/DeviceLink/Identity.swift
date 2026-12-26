import CryptoKit
import Foundation
import Security

/// The name a device goes by between your devices: eight random characters.
public enum DeviceID {
    public static func random() -> String {
        String((0..<8).map { _ in "abcdefghijklmnopqrstuvwxyz234567".randomElement()! })
    }
}

/// This device's P-256 key, and the self-signed certificate TLS needs around it. Only the key counts:
/// the other device compares it with the one it already trusts and looks at nothing else.
public struct LinkIdentity: @unchecked Sendable {
    let key: P256.Signing.PrivateKey
    let secIdentity: SecIdentity

    /// The private key, to be kept in this device's Keychain and nowhere else.
    public var privateKey: Data { key.x963Representation }
    /// 65 bytes: what the other device needs to trust this one.
    public var publicKey: Data { key.publicKey.x963Representation }

    public init() throws {
        try self.init(P256.Signing.PrivateKey())
    }

    public init(privateKey: Data) throws {
        try self.init(P256.Signing.PrivateKey(x963Representation: privateKey))
    }

    private init(_ key: P256.Signing.PrivateKey) throws {
        self.key = key
        let attributes = [kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeyClass: kSecAttrKeyClassPrivate] as CFDictionary
        guard let secKey = SecKeyCreateWithData(key.x963Representation as CFData, attributes, nil),
              let certificate = SecCertificateCreateWithData(nil, try Self.certificate(for: key) as CFData),
              let identity = SecIdentityCreate(nil, certificate, secKey)
        else { throw LinkError.noIdentity }
        secIdentity = identity
    }

    /// The smallest X.509 certificate that will do, in DER. Apple has no call that makes one.
    static func certificate(for key: P256.Signing.PrivateKey) throws -> Data {
        let ecdsaWithSHA256 = der(0x30, der(0x06, Data([0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x04, 0x03, 0x02])))
        let name = der(0x30, der(0x31, der(0x30, der(0x06, Data([0x55, 0x04, 0x03])) + der(0x0C, Data("Mateo".utf8)))))
        let validity = der(0x30, der(0x17, Data("250101000000Z".utf8)) + der(0x17, Data("491231235959Z".utf8)))
        let version3 = der(0xA0, der(0x02, Data([2])))
        let serial = der(0x02, Data([1]))
        let body = der(0x30, version3 + serial + ecdsaWithSHA256 + name + validity + name + key.publicKey.derRepresentation)
        let signature = try key.signature(for: body).derRepresentation
        return der(0x30, body + ecdsaWithSHA256 + der(0x03, Data([0]) + signature))
    }

    private static func der(_ tag: UInt8, _ content: Data) -> Data {
        var length: [UInt8] = []
        if content.count < 128 {
            length = [UInt8(content.count)]
        } else {
            var rest = content.count
            while rest > 0 {
                length.insert(UInt8(rest & 0xFF), at: 0)
                rest >>= 8
            }
            length.insert(0x80 | UInt8(length.count), at: 0)
        }
        return Data([tag] + length) + content
    }
}
