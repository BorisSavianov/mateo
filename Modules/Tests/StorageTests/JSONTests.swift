import Foundation
@testable import Storage
import Testing

/// The exact text that fingerprints are made from (data reference, sections 1 and 19).
@Suite struct JSONTests {
    @Test func writesTheTextInTheDataReference() throws {
        let value = JSON.object(["b": .array([.int(1), .null, .string("1/2-1/2")]), "a": .string("é \"x\"\n")])
        #expect(value.text == #"{"a":"é \"x\"\n","b":[1,null,"1/2-1/2"]}"#)
        #expect(value.fingerprint == "417280aac05bebe1")
    }

    @Test func escapesOnlyWhatItMust() {
        #expect(JSON.string("\\ / \u{8}\t\u{c}\r\u{1f}\u{7f}\u{2028}😀").text == "\"\\\\ / \\b\\t\\f\\r\\u001f\u{7f}\u{2028}😀\"")
    }

    @Test func sortsKeysByTheirBytes() {
        // By UTF-16, as many programs sort, the emoji would come first.
        #expect(JSON.object(["\u{ff5a}": .int(1), "😀": .int(2), "a": .int(3), "Z": .int(4)]).text == "{\"Z\":4,\"a\":3,\"\u{ff5a}\":1,\"😀\":2}")
    }

    @Test func tellsBooleansNumbersAndNullApart() throws {
        let text = #"{"a":true,"b":1,"c":0,"d":false,"e":null,"f":1.5,"g":1799171026000,"h":-3}"#
        let value = try JSON(Data(text.utf8))
        #expect(value == .object(["a": .bool(true), "b": .int(1), "c": .int(0), "d": .bool(false), "e": .null,
                                  "f": .double(1.5), "g": .int(1_799_171_026_000), "h": .int(-3)]))
        #expect(value.text == text)
    }

    @Test func refusesWhatIsNotJSON() {
        #expect(throws: (any Error).self) { try JSON(Data("{".utf8)) }
        #expect(throws: (any Error).self) { try JSON(Data()) }
    }
}
