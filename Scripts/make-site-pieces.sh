#!/bin/bash
# Writes the app's pieces, as PieceShapes.swift draws them, into site/img/pieces.svg for the website.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

sed '/^import ChessCore$/d' Modules/Sources/BoardUI/Design/PieceShapes.swift >"$work/PieceShapes.swift"
cat >"$work/main.swift" <<'SWIFT'
import SwiftUI

func number(_ value: CGFloat) -> String {
    let text = String(format: "%.2f", value)
    return text.hasSuffix(".00") ? String(text.dropLast(3)) : text
}

func data(_ path: Path) -> String {
    var parts: [String] = []
    func point(_ at: CGPoint) -> String { "\(number(at.x)) \(number(at.y))" }
    path.forEach { element in
        switch element {
        case .move(let to): parts.append("M\(point(to))")
        case .line(let to): parts.append("L\(point(to))")
        case .quadCurve(let to, let control): parts.append("Q\(point(control)) \(point(to))")
        case .curve(let to, let first, let second): parts.append("C\(point(first)) \(point(second)) \(point(to))")
        case .closeSubpath: parts.append("Z")
        }
    }
    return parts.joined()
}

// The colours are those of PieceColours. Black's edge turns pale on a dark page, so the page may set it.
let sides = [("w", "#FFFFFF", "#101012", "#101012", 4.0), ("b", "#17171A", "var(--black-edge,#17171A)", "#F2F1EC", 2.4)]
let kinds: [(String, PieceKind)] = [("K", .king), ("Q", .queen), ("R", .rook), ("B", .bishop), ("N", .knight), ("P", .pawn)]

print(#"<svg xmlns="http://www.w3.org/2000/svg">"#)
for (side, body, edge, detail, width) in sides {
    for (letter, kind) in kinds {
        let figure = PieceShapes.figure(kind)
        print(#"<symbol id="\#(side)\#(letter)" viewBox="0 0 100 100">"#)
        for part in figure.body {
            print(#"<path d="\#(data(part))" style="fill:none;stroke:\#(edge);stroke-width:\#(number(width * 2));stroke-linejoin:round"/>"#)
        }
        for part in figure.body { print(#"<path d="\#(data(part))" style="fill:\#(body)"/>"#) }
        for cut in figure.cuts { print(#"<path d="\#(data(cut))" style="fill:none;stroke:\#(detail);stroke-width:4.5;stroke-linecap:round"/>"#) }
        for dot in figure.dots { print(#"<path d="\#(data(dot))" style="fill:\#(detail)"/>"#) }
        print("</symbol>")
    }
}
print("</svg>")
SWIFT
printf 'public enum PieceKind: CaseIterable, Sendable { case pawn, knight, bishop, rook, queen, king }\n' >"$work/PieceKind.swift"
swiftc -o "$work/pieces" "$work/PieceKind.swift" "$work/PieceShapes.swift" "$work/main.swift"
mkdir -p site/img
"$work/pieces" >site/img/pieces.svg
echo "site/img/pieces.svg"
