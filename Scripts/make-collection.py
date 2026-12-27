"""Makes the app's own file, App/Collection.sqlite, from Lichess's opening names and puzzles (both CC0).

usage: make-collection.py <folder with a.tsv to e.tsv> <output.sqlite> [--puzzles <lichess_db_puzzle.csv or .zst>]
                          [--count 150000] [--daily 2000] [--fixture <fixture.json>]

The lists come from https://github.com/lichess-org/chess-openings at 48a8c0e733facfdc9a3723fe882e51ec28014074.
Needs python-chess. A position is written as the first four fields of its FEN, with the en passant square
only where a pawn can take.

The puzzles (data reference, section 16): well liked, often played and with a settled rating, spread evenly over
the ratings as far as there are enough. Each solution is played through. The daily ones are rated 1000 to 1500,
in a fixed order where no two neighbours share a pattern. The app's puzzles were made on 27 December 2026 from
https://database.lichess.org/lichess_db_puzzle.csv.zst with the SHA-256
5ca83388981ff2f480ebc2e18f532bef820ec89312ec0583cd5c19a9d52ef12a. A later version of the file may only add puzzles, so
the choice depends on nothing but the puzzle file and the seed. Reading a .zst file needs the program zstd.
"""
import argparse, csv, hashlib, io, json, os, random, sqlite3, subprocess, sys
import chess, chess.pgn

KNOWN = {  # the hashes Git gives the files
    "a": "561099854a15dfb523759aa87993a1fe480a6abc", "b": "81e29d1a65aa7e7f0c607b5e47c140a08cfb72ae",
    "c": "c882c56bcf34c6325b9ca60d20afac2e55604f08", "d": "a829bac9d2f288b033d605e842f3b802379e3455",
    "e": "93a82e1f505e06256530736b45460738bd50e897",
}
# Themes that name a pattern on the board. The others say how long or how good a solution is, or which phase it's from.
PATTERNS = """advancedPawn anastasiaMate arabianMate attackingF2F7 attraction backRankMate balestraMate blindSwineMate bodenMate
capturingDefender castling clearance cornerMate defensiveMove deflection discoveredAttack discoveredCheck doubleBishopMate
doubleCheck dovetailMate enPassant epauletteMate exposedKing fork hangingPiece hookMate interference intermezzo killBoxMate
kingsideAttack morphysMate operaMate pillsburysMate pin promotion queensideAttack quietMove sacrifice skewer smotheredMate
swallowstailMate trappedPiece triangleMate underPromotion vukovicMate xRayAttack zugzwang""".split()
OTHERS = """advantage bishopEndgame checkFirst collinearMove crushing endgame equality knightEndgame long master masterVsMaster mate mateIn1
mateIn2 mateIn3 mateIn4 mateIn5 middlegame oneMove opening pawnEndgame queenEndgame queenRookEndgame rookEndgame short superGM
veryLong""".split()

arguments = argparse.ArgumentParser()
arguments.add_argument("folder")
arguments.add_argument("out")
arguments.add_argument("--puzzles")
arguments.add_argument("--count", type=int, default=150_000)
arguments.add_argument("--daily", type=int, default=2_000)
arguments.add_argument("--fixture")
arguments = arguments.parse_args()
folder, out = arguments.folder, arguments.out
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



def puzzle_rows(path):
    """The puzzles that are good enough: (id, fen, moves, rating, deviation, popularity, themes)."""
    if path.endswith(".zst"):
        lines = io.TextIOWrapper(subprocess.Popen(["zstd", "-dcq", path], stdout=subprocess.PIPE).stdout, "utf-8")
    else:
        lines = open(path, encoding="utf-8")
    for row in csv.DictReader(lines):
        if int(row["Popularity"]) >= 85 and int(row["NbPlays"]) >= 300 and int(row["RatingDeviation"]) <= 90:
            yield (row["PuzzleId"], row["FEN"], row["Moves"], int(row["Rating"]), int(row["RatingDeviation"]),
                   int(row["Popularity"]), row["Themes"].split())


def is_sound(fen, moves):
    """Every move is legal, and the last one is yours."""
    board, moves = chess.Board(fen), moves.split()
    if not board.is_valid() or len(moves) % 2 or not moves:
        return False
    for uci in moves:
        move = chess.Move.from_uci(uci)
        if move not in board.legal_moves:
            return False
        board.push(move)
    return True


def choose(puzzles, count):
    """As many from each band of 50 points as there are, but no more than an even share."""
    # A fixed, scattered order, which a longer puzzle file changes as little as possible. Only the first of each band
    # are kept in memory. That's far more than any band can need.
    order, keep = lambda p: hashlib.sha1(p[0].encode()).digest(), 20_000
    bands, sizes = {}, {}
    for puzzle in puzzles:
        number = puzzle[3] // 50
        band = bands.setdefault(number, [])
        sizes[number] = sizes.get(number, 0) + 1
        band.append(puzzle)
        if len(band) >= 2 * keep:
            band[:] = sorted(band, key=order)[:keep]
    chosen, left = [], count
    for place, number in enumerate(sorted(bands, key=lambda n: (sizes[n], n))):  # small ones first: what they lack goes to the others
        share = left // (len(bands) - place)
        band = sorted(bands[number], key=order)[:keep]
        if share > keep // 2:
            sys.exit("too few puzzles are kept for each band")
        good = []
        for puzzle in band:
            if len(good) == share:
                break
            if is_sound(puzzle[1], puzzle[2]):
                good.append(puzzle)
        chosen += good
        left -= len(good)
    return sorted(chosen)


def daily_order(puzzles, count):
    """The best liked ones rated 1000 to 1500, scattered, with no pattern twice in a row."""
    fit = sorted((p for p in puzzles if 1000 <= p[3] <= 1500), key=lambda p: (-p[5], hashlib.sha1(b"daily" + p[0].encode()).digest()))[:count]
    waiting = sorted(fit, key=lambda p: hashlib.sha1(b"order" + p[0].encode()).digest())
    order, before = [], set()
    while waiting:
        index = next((i for i, p in enumerate(waiting) if not before & set(p[6]) & set(PATTERNS)), 0)
        puzzle = waiting.pop(index)
        order.append(puzzle[0])
        before = set(puzzle[6])
    return order


puzzles = choose(puzzle_rows(arguments.puzzles), arguments.count) if arguments.puzzles else []
daily = {id: number for number, id in enumerate(daily_order(puzzles, arguments.daily))}
unknown = {theme for p in puzzles for theme in p[6]} - set(PATTERNS) - set(OTHERS)
if unknown:
    print("unknown themes, kept as no pattern:", " ".join(sorted(unknown)))
themes = {name: number for number, name in enumerate(sorted({theme for p in puzzles for theme in p[6]}), 1)}

if os.path.exists(out):
    os.remove(out)
db = sqlite3.connect(out)
db.executescript("""
create table info (version integer not null);
create table opening (position text primary key, code text not null, name text not null, moves text not null) without rowid;
create table puzzle (id text primary key, fen text not null, moves text not null, rating integer not null, deviation integer not null, daily integer)
  without rowid;
create table theme (id integer primary key, name text not null unique, pattern integer not null);
create table puzzle_theme (puzzle text not null, theme integer not null, primary key (puzzle, theme)) without rowid;
create index puzzle_rating on puzzle(rating);
create unique index puzzle_daily on puzzle(daily) where daily is not null;
""")
db.execute("insert into info values (1)")
db.executemany("insert into opening values (?, ?, ?, ?)", [(p, *n) for p, n in sorted(rows.items())])
db.executemany("insert into puzzle values (?, ?, ?, ?, ?, ?)", [(*p[:5], daily.get(p[0])) for p in puzzles])
db.executemany("insert into theme values (?, ?, ?)", [(number, name, name in PATTERNS) for name, number in themes.items()])
db.executemany("insert into puzzle_theme values (?, ?)", [(p[0], themes[theme]) for p in puzzles for theme in sorted(set(p[6]))])
db.commit()
db.execute("vacuum")
db.close()
print(f"{len(rows)} openings, {len(puzzles)} puzzles, {len(daily)} daily, {os.path.getsize(out)} bytes")
if arguments.fixture:
    random.seed(1)
    json.dump(random.sample(lines, 400), open(arguments.fixture, "w"), ensure_ascii=False, indent=0)
