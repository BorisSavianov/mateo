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

/// The opening names in the app's own file, which never changes (Scripts/make-collection.py).
public final class OpeningNames: Sendable {
    /// No named line is longer.
    private static let longest = 40
    private let file: DatabaseQueue

    public init(contentsOf url: URL) throws {
        var configuration = Configuration()
        configuration.readonly = true
        file = try DatabaseQueue(path: url.path, configuration: configuration)
    }

    /// Whether the position is one that a named line reaches.
    public func contains(_ position: Position) -> Bool {
        let key = position.fen.split(separator: " ").prefix(4).joined(separator: " ")
        return (try? file.read { try Row.fetchOne($0, sql: "select 1 from opening where position = ?", arguments: [key]) }) != nil
    }

    /// The last name the game reached. It goes by the positions, so another order of moves finds it too.
    public func name(of game: Game) throws -> Opening? {
        guard game.start == .start else { return nil }
        var position = game.start, reached: [String] = []
        for move in game.moves.prefix(Self.longest) {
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
