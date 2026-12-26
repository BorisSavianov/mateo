import Foundation

/// The patterns of the collection's puzzles, in words. A name this version doesn't know is left out.
enum PatternNames {
    static func name(_ pattern: String) -> String? {
        switch pattern {
        case "advancedPawn": String(localized: "Advanced pawn")
        case "anastasiaMate": String(localized: "Anastasia's mate")
        case "arabianMate": String(localized: "Arabian mate")
        case "attackingF2F7": String(localized: "Attack on f2 or f7")
        case "attraction": String(localized: "Attraction")
        case "backRankMate": String(localized: "Back-rank mate")
        case "balestraMate": String(localized: "Balestra mate")
        case "blindSwineMate": String(localized: "Blind swine mate")
        case "bodenMate": String(localized: "Boden's mate")
        case "capturingDefender": String(localized: "Taking the defender")
        case "castling": String(localized: "Castling")
        case "clearance": String(localized: "Clearance")
        case "cornerMate": String(localized: "Corner mate")
        case "defensiveMove": String(localized: "Defensive move")
        case "deflection": String(localized: "Deflection")
        case "discoveredAttack": String(localized: "Discovered attack")
        case "discoveredCheck": String(localized: "Discovered check")
        case "doubleBishopMate": String(localized: "Two-bishop mate")
        case "doubleCheck": String(localized: "Double check")
        case "dovetailMate": String(localized: "Dovetail mate")
        case "enPassant": String(localized: "En passant")
        case "epauletteMate": String(localized: "Epaulette mate")
        case "exposedKing": String(localized: "Exposed king")
        case "fork": String(localized: "Fork")
        case "hangingPiece": String(localized: "Hanging piece")
        case "hookMate": String(localized: "Hook mate")
        case "interference": String(localized: "Interference")
        case "intermezzo": String(localized: "In-between move")
        case "killBoxMate": String(localized: "Kill box mate")
        case "kingsideAttack": String(localized: "Kingside attack")
        case "morphysMate": String(localized: "Morphy's mate")
        case "operaMate": String(localized: "Opera mate")
        case "pillsburysMate": String(localized: "Pillsbury's mate")
        case "pin": String(localized: "Pin")
        case "promotion": String(localized: "Promotion")
        case "queensideAttack": String(localized: "Queenside attack")
        case "quietMove": String(localized: "Quiet move")
        case "sacrifice": String(localized: "Sacrifice")
        case "skewer": String(localized: "Skewer")
        case "smotheredMate": String(localized: "Smothered mate")
        case "swallowstailMate": String(localized: "Swallow's tail mate")
        case "trappedPiece": String(localized: "Trapped piece")
        case "triangleMate": String(localized: "Triangle mate")
        case "underPromotion": String(localized: "Underpromotion")
        case "vukovicMate": String(localized: "Vukovic mate")
        case "xRayAttack": String(localized: "X-ray attack")
        case "zugzwang": String(localized: "Zugzwang")
        default: nil
        }
    }

    static func list(_ patterns: [String]) -> String? {
        let names = patterns.compactMap(name)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }
}
