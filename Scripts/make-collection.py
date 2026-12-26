"""Makes the app's own file, App/Collection.sqlite, from Lichess's opening names (CC0).

usage: make-collection.py <folder with a.tsv to e.tsv> <output.sqlite> [<fixture.json>]

The lists come from https://github.com/lichess-org/chess-openings at 48a8c0e733facfdc9a3723fe882e51ec28014074.
Needs python-chess. A position is written as the first four fields of its FEN, with the en passant square
only where a pawn can take. Milestone 9 adds the puzzles to the same file.
"""
import csv, hashlib, io, json, os, random, sqlite3, sys
import chess, chess.pgn

KNOWN = {  # the hashes Git gives the files
    "a": "561099854a15dfb523759aa87993a1fe480a6abc", "b": "81e29d1a65aa7e7f0c607b5e47c140a08cfb72ae",
    "c": "c882c56bcf34c6325b9ca60d20afac2e55604f08", "d": "a829bac9d2f288b033d605e842f3b802379e3455",
    "e": "93a82e1f505e06256530736b45460738bd50e897",
}
folder, out = sys.argv[1], sys.argv[2]
rows, lines = {}, []
for letter, known in KNOWN.items():
    data = open(os.path.join(folder, letter + ".tsv"), "rb").read()
    if hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest() != known:
        sys.exit(f"{letter}.tsv is not the recorded version")
    for row in csv.DictReader(io.StringIO(data.decode()), delimiter="\t"):
        game = chess.pgn.read_game(io.StringIO(row["pgn"]))
        if game.errors:
            sys.exit(f"{row['name']}: {game.errors}")
        board = game.end().board()
        position = board.epd(en_passant="legal")
        if position in rows:
            sys.exit(f"twice: {position}")
        moves = " ".join(m.uci() for m in game.mainline_moves())
        rows[position] = (row["eco"], row["name"], moves)
        lines.append([moves, row["eco"], row["name"]])

if os.path.exists(out):
    os.remove(out)
db = sqlite3.connect(out)
db.executescript("""
create table info (version integer not null);
create table opening (position text primary key, code text not null, name text not null, moves text not null) without rowid;
""")
db.execute("insert into info values (1)")
db.executemany("insert into opening values (?, ?, ?, ?)", [(p, *n) for p, n in sorted(rows.items())])
db.commit()
db.execute("vacuum")
db.close()
print(f"{len(rows)} openings, {os.path.getsize(out)} bytes")
if len(sys.argv) > 3:
    random.seed(1)
    json.dump(random.sample(lines, 400), open(sys.argv[3], "w"), ensure_ascii=False, indent=0)
