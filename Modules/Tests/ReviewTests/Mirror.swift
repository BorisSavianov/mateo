import ChessCore

// The same position with the colours swapped and the board turned, so that every rule is tried for both sides.

func mirrored(square: String) -> String {
    let characters = Array(square)
    return "\(characters[0])\(9 - characters[1].wholeNumberValue!)"
}

func mirrored(fen: String) -> String {
    func swapped(_ text: Substring) -> String {
        String(text.map { $0.isUppercase ? Character($0.lowercased()) : Character($0.uppercased()) })
    }
    var fields = fen.split(separator: " ").map(String.init)
    fields[0] = fields[0].split(separator: "/").reversed().map { swapped($0) }.joined(separator: "/")
    fields[1] = fields[1] == "w" ? "b" : "w"
    if fields[2] != "-" { fields[2] = swapped(fields[2][...]) }
    if fields[3] != "-" { fields[3] = mirrored(square: fields[3]) }
    return fields.joined(separator: " ")
}

/// Moves as `"e2e4 e7e8q"`, turned the same way.
func mirrored(line: String) -> String {
    line.split(separator: " ").map { move in
        let text = String(move)
        return mirrored(square: String(text.prefix(2))) + mirrored(square: String(text.dropFirst(2).prefix(2)))
            + String(text.dropFirst(4))
    }.joined(separator: " ")
}
