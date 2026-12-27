import Foundation
import Testing
@testable import GameSession

/// Every message of the data reference, section 11, with its keys and its limit.
@Suite struct LinkMessageTests {
    private static let record = Data(#"{"id":"ab","log":"e2e4","v":1,"new":{"kept":true}}"#.utf8)

    static let all: [(LinkMessage, String)] = [
        (.hello(link: 1, lowest: 1, device: "k7q2m4xa"), #"{"device":"k7q2m4xa","k":"hello","link":1,"lowest":1}"#),
        (.refuse(updateMe: true), #"{"k":"refuse","why":"update-me"}"#),
        (.refuse(updateMe: false), #"{"k":"refuse","why":"update-you"}"#),
        (.mine(game: nil), #"{"game":null,"k":"mine"}"#),
        (.game(nil, open: false, inv: nil), #"{"game":null,"inv":null,"k":"game","open":false}"#),
        (.invite(inv: 7, to: .new(side: .white, clock: "600+0", start: nil)), #"{"clock":"600+0","inv":7,"k":"invite","side":"w","start":null}"#),
        (.withdraw(inv: 7), #"{"inv":7,"k":"withdraw"}"#),
        (.declineInvitation(inv: 7), #"{"inv":7,"k":"no"}"#),
        (.declineDraw(offer: 9), #"{"k":"no","offer":9}"#),
        (.accept(inv: 7, game: nil), #"{"game":null,"inv":7,"k":"yes"}"#),
        (.acceptDraw(offer: 9), #"{"k":"yes","offer":9}"#),
        (.made(id: "ab", n: 0, event: "e2e4", left: 600_000), #"{"e":"e2e4","id":"ab","k":"made","left":600000,"n":0}"#),
        (.played(id: "ab", n: 1, event: "1-0:resignation", left: nil), #"{"e":"1-0:resignation","id":"ab","k":"played","left":null,"n":1}"#),
        (.offer(id: "ab", offer: 9, n: 2), #"{"id":"ab","k":"offer","n":2,"offer":9}"#),
        (.ping(id: nil, n: 0), #"{"id":null,"k":"ping","n":0}"#),
        (.leave(id: "ab"), #"{"id":"ab","k":"leave"}"#),
    ]

    @Test(arguments: all.indices) func writtenAsInTheReference(index: Int) throws {
        let (message, text) = Self.all[index]
        let data = try #require(message.encoded())
        #expect(String(decoding: data, as: UTF8.self) == text)
        #expect(LinkMessage(data) == message)
    }

    @Test func aRecordKeepsKeysThisAppDoesNotKnow() throws {
        for message in [LinkMessage.mine(game: Self.record), .game(Self.record, open: true, inv: 7),
                        .invite(inv: 7, to: .existing(Self.record)), .accept(inv: 7, game: Self.record)] {
            let data = try #require(message.encoded())
            let read = try #require(LinkMessage(data))
            #expect(read.record.map { String(decoding: $0, as: UTF8.self) } == #"{"id":"ab","log":"e2e4","new":{"kept":true},"v":1}"#)
        }
    }

    @Test func unknownKindsAndKeysAreIgnored() {
        #expect(LinkMessage(Data(#"{"k":"wave","id":"ab"}"#.utf8)) == nil)
        #expect(LinkMessage(Data(#"{"k":"leave","id":"ab","later":[1,2]}"#.utf8)) == .leave(id: "ab"))
        #expect(LinkMessage(Data(#"{"k":"pair","step":1,"data":"00"}"#.utf8)) == nil)
    }

    @Test(arguments: [
        "", "[]", "{}", #"{"k":1}"#, #"{"k":"made","id":"ab","n":-1,"e":"e2e4","left":1}"#, #"{"k":"made","id":"ab","n":1.5,"e":"e2e4"}"#,
        #"{"k":"made","id":"ab","n":0,"e":"e2e4","left":-1}"#, #"{"k":"leave"}"#, #"{"k":"mine","game":7}"#,
        #"{"k":"invite","inv":1,"side":"x","clock":null,"start":null}"#, #"{"k":"hello","link":1}"#,
    ]) func whatCannotBeReadIsIgnored(text: String) {
        #expect(LinkMessage(Data(text.utf8)) == nil)
    }

    @Test func nothingOver256KBIsWrittenOrRead() {
        let long = String(repeating: "a", count: LinkMessage.limit)
        #expect(LinkMessage.leave(id: long).encoded() == nil)
        #expect(LinkMessage(Data(#"{"k":"leave","id":"\#(long)"}"#.utf8)) == nil)
    }

    @Test func versions() {
        let now = LinkVersion(link: 1, lowest: 1)
        #expect(now.common(with: LinkVersion(link: 3, lowest: 1)) == .use(1))
        #expect(now.common(with: LinkVersion(link: 3, lowest: 2)) == .updateMe)
        #expect(LinkVersion(link: 3, lowest: 2).common(with: now) == .updateOther)
    }
}
