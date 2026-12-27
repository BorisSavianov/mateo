import Foundation
import GRDB
import Storage
import Testing

@Suite struct PuzzlePatternsTests {
    let folder = Folder()

    /// The tables as `Scripts/make-collection.py` makes them.
    private func file(_ sql: String) throws -> URL {
        let url = folder.url.appending(path: "Collection.sqlite")
        try DatabaseQueue(path: url.path).write { try $0.execute(sql: sql) }
        return url
    }

    @Test func givesThePatternsOfEachPuzzleAskedFor() throws {
        let patterns = try PuzzlePatterns(contentsOf: file("""
            create table theme (id integer primary key, name text not null unique, pattern integer not null);
            create table puzzle_theme (puzzle text not null, theme integer not null, primary key (puzzle, theme)) without rowid;
            insert into theme values (1, 'fork', 1), (2, 'pin', 1), (3, 'short', 0);
            insert into puzzle_theme values ('a', 1), ('a', 2), ('a', 3), ('b', 2), ('c', 3), ('d', 1);
            """))
        // `short` says how long the solution is, which is no pattern.
        #expect(try patterns.patterns(of: ["a", "b", "c", "gone", "50d8:41", "a"]) == ["a": ["fork", "pin"], "b": ["pin"]])
        #expect(try patterns.patterns(of: []) == [:])
    }

    @Test func aFileWithoutPuzzlesHasNoPatterns() throws {
        #expect(try PuzzlePatterns(contentsOf: file("create table info (version integer not null)")).patterns(of: ["a"]) == [:])
    }
}
