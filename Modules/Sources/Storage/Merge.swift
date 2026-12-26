import CryptoKit
import Foundation

/// How two versions of one record become one (data reference, section 8). The rules look only at the two
/// versions in front of them. `theirs` is the version from iCloud.
enum Merge {
    /// Settings and practice days are tables of entries.
    static func table(_ mine: JSON, _ theirs: JSON) -> JSON {
        var result = union(mine, theirs)
        result["v"] = .int(max(mine["v"]?.int ?? 1, theirs["v"]?.int ?? 1))
        result["e"] = .object(latest(mine["e"], theirs["e"]))
        return .object(result)
    }

    /// Two versions of one game, and a second game if they were played on differently.
    static func game(_ mine: JSON, _ theirs: JSON) -> (result: JSON, second: JSON?) {
        let myGone = mine["gone"]?.bool == true, theirGone = theirs["gone"]?.bool == true
        if myGone || theirGone {
            if myGone && theirGone { return (later(mine, theirs, deleted), nil) }
            let (dead, living) = myGone ? (mine, theirs) : (theirs, mine)
            let unseen = deleted(living) > deleted(dead) || seen(living) != dead["del"]?["seen"]?.string
            return (unseen ? living : dead, nil)
        }

        let a = events(mine), b = events(theirs)
        guard b.starts(with: a) || a.starts(with: b) else {
            let first = zip(a, b).prefix { $0 == $1 }.count
            var second = object(mine)
            second["of"] = mine["of"]?.string == nil ? mine["id"] : mine["of"]
            second["id"] = .string(secondID(mine["id"]?.string ?? "", a.prefix(first + 1)))
            return (theirs, .object(second))
        }

        var result = union(mine, theirs)
        result["v"] = .int(max(mine["v"]?.int ?? 1, theirs["v"]?.int ?? 1))
        let play = a.count != b.count ? (a.count > b.count ? mine : theirs) : later(mine, theirs) { Stamp($0["played"]) ?? .never }
        for key in ["log", "left", "now", "played"] { result[key] = play[key] }
        // The same moves: what a file said beyond them is never dropped for a version without it.
        result["pgn"] = play["pgn"] ?? (a.count == b.count ? mine["pgn"] ?? theirs["pgn"] : nil)
        result["aids"] = .array(Set((mine["aids"]?.array ?? []).compactMap(\.int) + (theirs["aids"]?.array ?? []).compactMap(\.int))
            .sorted().map(JSON.int))
        let moves = play["log"].map(\.fingerprint)
        let reviews = [mine["review"], theirs["review"]].compactMap(\.self).filter { $0["moves"]?.string == moves }
        result["review"] = reviews.max(by: worse)
        result["notes"] = .object(latest(mine["notes"], theirs["notes"]))
        result["del"] = deletion(mine, theirs, .object(result))
        return (.object(result), nil)
    }

    /// The fingerprint a review names the moves it was made from by.
    static func moves(_ game: JSON) -> String { (game["log"] ?? .string("")).fingerprint }

    /// Every entry of either table. Where both have one, the later stamp wins, then the larger text.
    static func latest(_ a: JSON?, _ b: JSON?) -> [String: JSON] {
        object(a).merging(object(b)) { mine, theirs in
            later(mine, theirs) { Stamp($0.array?.count == 2 ? $0.array?[1] : nil) ?? .never }
        }
    }

    /// The one with the higher rank; if both rank the same, the one whose text is larger, so that both
    /// devices choose alike.
    private static func later<Rank: Comparable>(_ a: JSON, _ b: JSON, _ rank: (JSON) -> Rank) -> JSON {
        let x = rank(a), y = rank(b)
        if x != y { return x > y ? a : b }
        return a.text.utf8.lexicographicallyPrecedes(b.text.utf8) ? b : a
    }

    private static func deletion(_ mine: JSON, _ theirs: JSON, _ result: JSON) -> JSON? {
        guard let a = mine["del"], let b = theirs["del"] else { return mine["del"] ?? theirs["del"] }
        let at = { (del: JSON) in Stamp(del["at"]) ?? .never }
        switch (a["on"]?.bool == true, b["on"]?.bool == true) {
        case (false, false): return later(a, b, at)
        case (true, true):
            var both = object(later(a, b, at))
            both["seen"] = .string(seen(result))
            return .object(both)
        case (let mineOn, _):
            let (on, off) = mineOn ? (a, b) : (b, a)
            if at(on) < at(off) { return off } // brought back later, on purpose
            return on["seen"]?.string == seen(result) ? on : off // else the deletion missed a change
        }
    }

    /// What a deletion remembers of a game.
    static func seen(_ game: JSON) -> String {
        var rest = object(game)
        for key in ["v", "id", "of", "kind", "left", "now", "played", "review", "del"] { rest[key] = nil }
        return JSON.object(rest).fingerprint
    }

    private static func deleted(_ game: JSON) -> Stamp { Stamp(game["del"]?["at"]) ?? .never }

    /// True if review `a` is the worse of the two: an older engine, then a smaller search (second pass
    /// first), then fewer entries, then the smaller fingerprint.
    private static func worse(_ a: JSON, _ b: JSON) -> Bool {
        func rank(_ review: JSON) -> [Int] {
            let engine = review["engine"]?.string ?? ""
            let version = engine.split(separator: "-").last.flatMap { Int($0) } ?? 0
            let size = review["size"]?.array?.compactMap(\.int) ?? []
            let entries = (review["scores"]?.array?.count ?? 0) + object(review["key"]).count
            return [version, size.count > 1 ? size[1] : 0, size.first ?? 0, entries]
        }
        let x = rank(a), y = rank(b)
        return x != y ? x.lexicographicallyPrecedes(y) : a.fingerprint < b.fingerprint
    }

    private static func secondID(_ id: String, _ events: ArraySlice<Substring>) -> String {
        let text = ([Substring(id)] + events).joined(separator: " ")
        return SHA256.hash(data: Data(text.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    private static func events(_ game: JSON) -> [Substring] { (game["log"]?.string ?? "").split(separator: " ") }

    /// Theirs, plus any key that only mine has.
    private static func union(_ mine: JSON, _ theirs: JSON) -> [String: JSON] {
        object(theirs).merging(object(mine)) { theirs, _ in theirs }
    }

    private static func object(_ json: JSON?) -> [String: JSON] {
        if case .object(let object) = json { object } else { [:] }
    }
}
