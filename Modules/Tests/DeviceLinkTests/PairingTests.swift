import Foundation
import Testing
@testable import DeviceLink

/// Pairing with a six-digit code (data reference, section 11), with the test values of section 19.
@Suite struct PairingTests {
    private static let phoneKey = Data([4] + [UInt8](repeating: 0x11, count: 64))
    private static let macKey = Data([4] + [UInt8](repeating: 0x22, count: 64))
    private static let phoneNumber = Data(repeating: 0x33, count: 32)
    private static let macNumber = Data(repeating: 0x44, count: 32)

    @Test func theExampleValues() {
        let commitment = Pairing.commitment(phone: Self.phoneKey, mac: Self.macKey, number: Self.phoneNumber)
        #expect(commitment.map { String(format: "%02x", $0) }.joined()
            == "67acf6230745bb6659db535e41e6aec8cd9e52002ba43abe3a05ea12f60a2e46")
        #expect(Pairing.code(phone: Self.phoneKey, mac: Self.macKey, phoneNumber: Self.phoneNumber, macNumber: Self.macNumber) == "116085")
    }

    /// Both ends, with what each sent carried to the other.
    private struct Both {
        var phone: Pairing
        var mac: Pairing
        var seen: [PairingRole: [PairingEffect]] = [.iphone: [], .mac: []]

        init(phoneSees: Data = PairingTests.macKey, macSees: Data = PairingTests.phoneKey) {
            phone = Pairing(role: .iphone, own: PairingTests.phoneKey, peer: phoneSees, number: PairingTests.phoneNumber)
            mac = Pairing(role: .mac, own: PairingTests.macKey, peer: macSees, number: PairingTests.macNumber)
        }

        mutating func run(_ role: PairingRole, _ effects: [PairingEffect]) {
            seen[role]! += effects
            for case .send(let data) in effects {
                if role == .iphone { run(.mac, mac.receive(data, at: .zero)) } else { run(.iphone, phone.receive(data, at: .zero)) }
            }
        }

        mutating func begin() {
            run(.mac, mac.start(at: .zero))
            run(.iphone, phone.start(at: .zero))
        }
    }

    @Test func bothShowTheSameCodeAndBothMustConfirm() {
        var both = Both()
        both.begin()
        #expect(both.phone.code == "116085" && both.mac.code == "116085")
        both.run(.iphone, both.phone.confirm(at: .zero))
        #expect(both.seen[.iphone]!.last != .trust(Self.macKey) && !both.seen[.mac]!.contains(.trust(Self.phoneKey)))
        both.run(.mac, both.mac.confirm(at: .zero))
        #expect(both.seen[.iphone]!.contains(.trust(Self.macKey)) && both.seen[.mac]!.contains(.trust(Self.phoneKey)))
        #expect(both.phone.isOver && both.mac.isOver)
    }

    @Test func theStepsAsTheyAreWritten() throws {
        var mac = Pairing(role: .mac, own: Self.macKey, peer: Self.phoneKey, number: Self.macNumber)
        var phone = Pairing(role: .iphone, own: Self.phoneKey, peer: Self.macKey, number: Self.phoneNumber)
        #expect(mac.start(at: .zero).isEmpty)
        guard case .send(let first) = phone.start(at: .zero).first else { Issue.record("no first step"); return }
        #expect(String(decoding: first, as: UTF8.self) == #"{"data":"67acf6230745bb6659db535e41e6aec8cd9e52002ba43abe3a05ea12f60a2e46","k":"pair","step":1}"#)
        guard case .send(let second) = mac.receive(first, at: .zero).first else { Issue.record("no second step"); return }
        #expect(String(decoding: second, as: UTF8.self) == #"{"data":"\#(String(repeating: "44", count: 32))","k":"pair","step":2}"#)
    }

    /// Someone in between has to choose its numbers before it has seen the players', so the two codes differ.
    @Test func someoneInBetweenShowsDifferentCodes() {
        let middle = Data([4] + [UInt8](repeating: 0x55, count: 64))
        var withPhone = Pairing(role: .mac, own: middle, peer: Self.phoneKey, number: Data(repeating: 9, count: 32))
        var phone = Pairing(role: .iphone, own: Self.phoneKey, peer: middle, number: Self.phoneNumber)
        var withMac = Pairing(role: .iphone, own: middle, peer: Self.macKey, number: Data(repeating: 8, count: 32))
        var mac = Pairing(role: .mac, own: Self.macKey, peer: middle, number: Self.macNumber)
        func carry(_ a: inout Pairing, _ b: inout Pairing) {
            var queue: [(Bool, PairingEffect)] = b.start(at: .zero).map { (false, $0) } + a.start(at: .zero).map { (true, $0) }
            while !queue.isEmpty {
                let (fromA, effect) = queue.removeFirst()
                guard case .send(let data) = effect else { continue }
                queue += fromA ? b.receive(data, at: .zero).map { (false, $0) } : a.receive(data, at: .zero).map { (true, $0) }
            }
        }
        carry(&phone, &withPhone)
        carry(&withMac, &mac)
        #expect(phone.code != nil && mac.code != nil && phone.code != mac.code)
    }

    @Test(arguments: [
        #"{"k":"pair","step":3,"data":"00"}"#, #"{"k":"pair","step":4,"data":"636f6e6669726d6564"}"#,
        #"{"k":"pair","step":1,"data":"zz"}"#, #"{"k":"hello","link":1}"#, "nonsense",
    ]) func anythingOutOfPlaceThrowsItAllAway(text: String) {
        var mac = Pairing(role: .mac, own: Self.macKey, peer: Self.phoneKey, number: Self.macNumber)
        _ = mac.start(at: .zero)
        #expect(mac.receive(Data(text.utf8), at: .zero) == [.failed])
        #expect(mac.isOver && mac.confirm(at: .zero).isEmpty)
    }

    @Test func aChangedNumberFailsTheCheck() {
        var mac = Pairing(role: .mac, own: Self.macKey, peer: Self.phoneKey, number: Self.macNumber)
        var phone = Pairing(role: .iphone, own: Self.phoneKey, peer: Self.macKey, number: Self.phoneNumber)
        _ = mac.start(at: .zero)
        guard case .send(let first) = phone.start(at: .zero).first else { return }
        _ = mac.receive(first, at: .zero)
        let other = #"{"data":"\#(String(repeating: "99", count: 32))","k":"pair","step":3}"#
        #expect(mac.receive(Data(other.utf8), at: .zero) == [.failed] && mac.code == nil)
    }

    @Test func noAndTheEndOfTwoMinutesThrowItAway() {
        var both = Both()
        both.begin()
        #expect(both.phone.deny() == [.failed] && both.phone.confirm(at: .zero).isEmpty)
        #expect(both.mac.tick(at: .seconds(119)).isEmpty)
        #expect(both.mac.tick(at: .seconds(120)) == [.failed])
        var late = Both()
        late.begin()
        #expect(late.phone.confirm(at: .seconds(121)) == [.failed])
    }
}
