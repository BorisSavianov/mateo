import ChessCore
import Foundation
import GRDB

public struct Opening: Sendable, Equatable {
    /// The code of the Encyclopaedia of Chess Openings, such as C55.
    public let code: String
    public let name: String

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }
}

/// An opening with the moves that lead to it.
public struct OpeningLine: Sendable, Equatable, Identifiable {
    public let opening: Opening
    public let moves: [Move]
    public var id: [Move] { moves }

    public init(opening: Opening, moves: [Move]) {
        self.opening = opening
        self.moves = moves
    }
}

/// The opening names in the app's own file, which never changes (Scripts/make-collection.py).
public final class OpeningNames: Sendable {
    /// No named line is longer.
    static let longest = 40
    private let file: DatabaseQueue

    public init(contentsOf url: URL) throws {
        var configuration = Configuration()
        configuration.readonly = true
        file = try DatabaseQueue(path: url.path, configuration: configuration)
    }

    /// Every named line, by name.
    public func all() throws -> [OpeningLine] {
        try file.read { db in
            try Row.fetchAll(db, sql: "select code, name, moves from opening order by name").map { row in
                let moves: String = row["moves"]
                return OpeningLine(opening: Opening(code: row["code"], name: row["name"]), moves: moves.split(separator: " ").compactMap { Move(uci: $0) })
            }
        }
    }

    /// Whether the position is one that a named line reaches.
    public func contains(_ position: Position) -> Bool {
        let key = position.fen.split(separator: " ").prefix(4).joined(separator: " ")
        return (try? file.read { try Row.fetchOne($0, sql: "select 1 from opening where position = ?", arguments: [key]) }) != nil
    }

    /// The last name the game reached. It goes by the positions, so another order of moves finds it too.
    public func name(of game: Game) throws -> Opening? {
        guard game.start == .start else { return nil }
        return try name(after: game.moves)
    }

    /// The same for moves from the usual starting position.
    public func name(after moves: [Move]) throws -> Opening? {
        var position = Position.start, reached: [String] = []
        for move in moves.prefix(Self.longest) {
            guard position.legalMoves().contains(move) else { break }
            position = position.applying(move)
            reached.append(position.fen.split(separator: " ").prefix(4).joined(separator: " "))
        }
        return try file.read { db in
            for position in reached.reversed() {
                if let row = try Row.fetchOne(db, sql: "select code, name from opening where position = ?", arguments: [position]) {
                    return Opening(code: row["code"], name: row["name"])
                }
            }
            return nil
        }
    }
}
