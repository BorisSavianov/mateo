import ChessCore
import Foundation
@testable import GameSession
import Testing

/// What a Mac and an iPhone sent each other in one evening of 1.0.0. The same evening must send the same bytes,
/// so that 1.0 and later versions still play each other.
@Suite struct ReleasedLinkTests {
    @Test func theSameEveningSendsWhat100Sent() throws {
        var pair = LinkPair.playing(host: .white, clock: "600+2")
        for uci in ["e2e4", "e7e5", "f1c4", "b8c6"] { pair.wait(3); pair.play(uci) }
        pair.act(.guest, .offerDraw)
        pair.act(.host, .declineDraw)
        pair.wait(2)
        pair.disconnect()
        pair.wait(5)
        pair.connect()
        for uci in ["d1h5", "g8f6", "h5f7"] { pair.wait(4); pair.play(uci) }
        pair.act(.guest, .invite(side: .white, control: nil, start: nil))
        pair.act(.host, .accept)
        pair.play("d2d4")
        pair.act(.guest, .finishLater)
        let url = try #require(Bundle.module.url(forResource: "Fixtures/link-1.0.0.txt", withExtension: nil))
        let recorded = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        let now = pair.sent.map { ($0.from == .host ? "mac " : "iphone ") + String(decoding: $0.message.encoded()!, as: UTF8.self) }
        #expect(now.count == recorded.count)
        for (line, (mine, theirs)) in zip(now, recorded).enumerated() { #expect(mine == String(theirs), "line \(line + 1)") }
        // And each of theirs is still understood.
        for line in recorded { #expect(LinkMessage(Data(line.drop { $0 != " " }.dropFirst().utf8)) != nil) }
        #expect(pair.agrees)
    }
}
