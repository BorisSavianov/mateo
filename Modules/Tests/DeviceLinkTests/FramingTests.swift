import Foundation
import Testing
@testable import DeviceLink

/// Each message is its length (four bytes, the highest first) and then its bytes, at most 256 KB.
@Suite struct FramingTests {
    @Test func aFrameStartsWithItsLength() throws {
        #expect(try Frames.frame(Data("abc".utf8)) == Data([0, 0, 0, 3, 97, 98, 99]))
    }

    @Test func messagesComeOutWholeHoweverTheBytesArrive() throws {
        let stream = try Frames.frame(Data("one".utf8)) + Frames.frame(Data()) + Frames.frame(Data("three".utf8))
        for size in [1, 2, 5, stream.count] {
            var reader = Frames.Reader()
            var messages: [Data] = []
            for start in stride(from: 0, to: stream.count, by: size) {
                messages += try reader.read(stream.subdata(in: start..<min(start + size, stream.count)))
            }
            #expect(messages == [Data("one".utf8), Data(), Data("three".utf8)])
        }
    }

    @Test func aMessageOverTheLimitIsRefusedBothWays() throws {
        #expect(throws: LinkError.tooLarge) { _ = try Frames.frame(Data(count: 256 * 1024 + 1)) }
        var reader = Frames.Reader()
        #expect(throws: LinkError.tooLarge) { _ = try reader.read(Data([0, 4, 0, 1])) } // announces 262,145 bytes
        #expect(try Frames.frame(Data(count: 256 * 1024)).count == 256 * 1024 + 4)
    }
}
