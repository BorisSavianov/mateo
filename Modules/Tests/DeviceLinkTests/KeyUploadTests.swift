import Foundation
import Testing
@testable import DeviceLink

/// D-057: if the other device's key, or the device itself, hasn't appeared after a minute, the key is uploaded
/// again.
@Suite struct KeyUploadTests {
    @Test func afterAMinuteItIsTakenBackAndPublishedAgain() {
        var upload = KeyUpload()
        upload.search(at: .seconds(10))
        #expect(upload.tick(at: .seconds(69)) == nil)
        #expect(upload.next == .seconds(70))
        #expect(upload.tick(at: .seconds(70)) == .withdraw)
        #expect(upload.tick(at: .seconds(99)) == nil)
        #expect(upload.next == .seconds(100))
        #expect(upload.tick(at: .seconds(100)) == .publish)
        #expect(upload.tick(at: .seconds(1_000)) == nil && upload.next == nil)
    }

    @Test func notOnceTheOtherDeviceHasAppeared() {
        var upload = KeyUpload()
        upload.search(at: .zero)
        upload.appeared()
        #expect(upload.tick(at: .seconds(600)) == nil && upload.next == nil)
    }

    /// Taken back and not yet published, the key must not stay away, also if the other device appears meanwhile.
    @Test func aWithdrawnKeyComesBack() {
        var upload = KeyUpload()
        upload.search(at: .zero)
        #expect(upload.tick(at: .seconds(60)) == .withdraw)
        upload.appeared()
        #expect(upload.tick(at: .seconds(90)) == .publish)
    }

    @Test func eachSearchGetsItsOwnMinute() {
        var upload = KeyUpload()
        upload.search(at: .zero)
        upload.appeared()
        upload.search(at: .seconds(500))
        #expect(upload.tick(at: .seconds(560)) == .withdraw)
    }
}
