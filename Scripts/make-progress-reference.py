#!/usr/bin/env python3
"""Makes Modules/Tests/ProgressTests/Fixtures/progress.json: made-up histories as raw records, and the figures the
Progress screen should show for them.

The figures are worked out here from the records alone, following docs/plans/chess-data-reference.md (sections 3, 4, 13
and 16) and not the app's code, so that the two can disagree. Needs nothing but Python 3.9. The same numbers are drawn
every time.

    python3 Scripts/make-progress-reference.py
"""
import bisect, calendar, datetime, json, math, pathlib, random

OUT = pathlib.Path(__file__).resolve().parent.parent / "Modules/Tests/ProgressTests/Fixtures/progress.json"
DAY = 86_400_000
Q = math.log(10) / 400
SETTINGS = [600, 800, 1000, 1200, 1400, 1600, 1800, 2000, 2200]
LABELS = [600, 750, 925, 1150, 1250, 1400, 1550, 1750, 2050]
STYLES = ["natural", "aggressive", "solid", "tricky"]
PATTERNS = ["fork", "pin", "skewer", "backRankMate", "discoveredAttack", "hangingPiece", "deflection"]


# ---- the rules ----------------------------------------------------------------------------------------------------

def half_up(x):
    return math.floor(x + 0.5)


def line(x, xs, ys):
    if x <= xs[0]: return ys[0]
    if x >= xs[-1]: return ys[-1]
    i = bisect.bisect_right(xs, x) - 1
    share = (x - xs[i]) / (xs[i + 1] - xs[i])
    return ys[i] * (1 - share) + ys[i + 1] * share


def base_label(setting, style):
    return line(setting, SETTINGS, LABELS) + (50 if style == "tricky" else 0)


def setting_for(label, style, shift):
    return half_up(line(label - shift - (50 if style == "tricky" else 0), LABELS, SETTINGS))


def glicko(rating, deviation, opponent, opponent_deviation, score):
    g = 1 / math.sqrt(1 + 3 * Q ** 2 * opponent_deviation ** 2 / math.pi ** 2)
    e = 1 / (1 + 10 ** (-g * (rating - opponent) / 400))
    d = 1 / deviation ** 2 + Q ** 2 * g ** 2 * e * (1 - e)
    return min(3000, max(400, rating + Q / d * g * (score - e))), max(75, math.sqrt(1 / d))


def after_break(deviation, milliseconds):
    return min(350, math.sqrt(deviation ** 2 + 46.2 * max(milliseconds, 0) / DAY))


def whole(value):
    return isinstance(value, int) and not isinstance(value, bool)


def counted_games(records):
    """(time, id, base label, score) of every counted game, in order."""
    found = []
    for r in records:
        if r.get("gone") or r.get("kind") != "computer" or r.get("start") is not None or r.get("aids"): continue
        if (r.get("del") or {}).get("on"): continue
        words = r["log"].split()
        if len(words) < 2 or ":" not in words[-1] or any(w[0] == "<" for w in words): continue
        result = words[-1].split(":")[0]
        you = ((r.get("notes") or {}).get("you") or [None])[0]
        computer = r["white"] if "engine" in r["white"] else r["black"]
        if result not in ("1-0", "0-1", "1/2-1/2") or you not in ("w", "b") or not computer.get("engine", "").startswith("maia3"): continue
        score = 0.5 if result == "1/2-1/2" else float((result == "1-0") == (you == "w"))
        played = r.get("played") or [0, ""]
        found.append((played[0], r["id"], base_label(computer["setting"], computer["style"]), score))
    return sorted(found)


def entries(days):
    """Every usable entry of the day records: (stamp, date, value)."""
    for d in days:
        for value in d["e"].values():
            if isinstance(value, list) and len(value) == 2 and isinstance(value[0], dict) and value[1][0] > 0:
                yield tuple(value[1]), d["day"], value[0]


def figures(records, days, patterns):
    games, all_entries = counted_games(records), sorted(entries(days), key=lambda e: e[0])

    # Your strength, and the shift of all labels
    rating, deviation, last = 1000.0, 350.0, None
    for time, _, opponent, score in games:
        if last: deviation = after_break(deviation, time - last)
        rating, deviation = glicko(rating, deviation, opponent, 100, score)
        last = time
    typed = [v["r"] for _, _, v in all_entries if v.get("t") == "rating" and v["site"] == "chess.com" and v["pool"] == "rapid"
             and (v["r"] is None or 100 <= v["r"] <= 3500)]
    enough, shift = len(games) >= 10, 0.0
    if enough and typed and typed[-1] is not None:
        shift = 150 ** 2 / (150 ** 2 + deviation ** 2 + 75 ** 2) * (typed[-1] - rating)
    offered = [n for n in range(0, 4000, 50) if LABELS[0] + shift <= n <= LABELS[-1] + shift]
    you = rating + shift

    # Puzzles: the first try at each, in a session or as the daily one, with a known rating
    tries = [(stamp, date, v) for stamp, date, v in all_entries
             if v.get("t") == "try" and v.get("p") and isinstance(v.get("ok"), bool) and v.get("how") in ("session", "daily", "again", "own")]
    starts = [v["r"] for _, _, v in all_entries if v.get("t") == "start" and whole(v.get("r"))]
    puzzle, spread = float(min(3000, max(400, starts[0] if starts else 1200))), 350.0
    seen, before, by_day, results = set(), None, {}, {}
    for stamp, date, v in tries:
        if v["p"] in seen: continue
        seen.add(v["p"])
        if v["how"] in ("again", "own") or not whole(v.get("r")) or not whole(v.get("rd")) or not 1 <= v["r"] <= 4000 or not 0 <= v["rd"] <= 500:
            continue
        if before is not None: spread = after_break(spread, stamp[0] - before)
        puzzle, spread = glicko(puzzle, spread, v["r"], v["rd"], float(v["ok"]))
        before, by_day[date] = stamp[0], puzzle
        for name in patterns.get(v["p"], []):
            solved, tried = results.get(name, (0, 0))
            results[name] = (solved + v["ok"], tried + 1)
    themes = sorted(((name, t, s) for name, (s, t) in results.items() if t >= 5), key=lambda x: (-x[1], x[0]))
    practised = sorted({date for _, date, _ in tries})
    months = []
    for month in sorted({d[:7] for d in practised}):
        y, m = map(int, month.split("-"))
        first, length = calendar.monthrange(y, m)  # Monday is 0
        months.append({"month": month, "length": length, "weekday": (first + 1) % 7 + 1, "count": sum(d[:7] == month for d in practised)})

    return {
        "games": len(games), "missing": max(0, 10 - len(games)), "rating": rating, "deviation": deviation, "shift": shift,
        "range": [half_up((you - deviation) / 10) * 10, half_up((you + deviation) / 10) * 10] if enough else None,
        "suggested": max(offered, key=lambda n: (-abs(n - you), n)) if enough else None,
        "offered": offered,
        "labels": [[s, style, half_up((base_label(s, style) + shift) / 50) * 50] for s in range(600, 2201, 75) for style in STYLES],
        "settings": [[n, style, setting_for(n, style, shift)] for n in offered for style in STYLES],
        "puzzleRating": half_up(puzzle) if by_day else None,
        "puzzleRatingExact": puzzle, "puzzleDeviation": spread,
        "curve": [[date, half_up(by_day[date])] for date in sorted(by_day)],
        "themes": [[name, tried, solved, half_up(100 * solved / tried)] for name, tried, solved in themes],
        "practised": practised, "months": months,
    }


# ---- made-up histories --------------------------------------------------------------------------------------------

OPENINGS = ["e2e4 e7e5 g1f3 b8c6", "d2d4 d7d5 c2c4 e7e6", "e2e4 c7c5", "c2c4 g8f6 b1c3"]
DEVICES = [("k7q2m4xa", 2), ("b3c5d7ef", -5)]  # hours from UTC; the second one travels
T0 = 1_798_761_600_000  # 1 January 2027


def make_game(R, time, strength, **changes):
    setting, style, human = R.randrange(600, 2201), R.choice(STYLES), R.choice("wb")
    wins = 1 / (1 + 10 ** ((base_label(setting, style) - strength) / 400))
    x = R.random()
    result = "1/2-1/2" if x < 0.08 else ("1-0" if human == "w" else "0-1") if x < 0.08 + 0.92 * wins else ("0-1" if human == "w" else "1-0")
    computer = {"engine": "maia3-23m-1", "setting": setting, "label": half_up(base_label(setting, style) / 50) * 50, "style": style,
                "opening": None, "pace": "natural"}
    game = {"v": 1, "id": f"{R.getrandbits(128):032x}", "of": None, "kind": "computer", "begun": "2027-01-05T19:42:10+02:00", "start": None,
            "white": {} if human == "w" else computer, "black": computer if human == "w" else {}, "clock": "600+0",
            "log": f"{R.choice(OPENINGS)} {result}:{'agreement' if '/' in result else 'resignation'}", "left": [], "now": None, "aids": [],
            "played": [time, R.choice(DEVICES)[0]], "notes": {"you": [human, [0, ""]]}, "del": {"on": False, "at": [0, ""], "seen": None}}
    game.update(changes)
    return game


def make_games(R, count, strength, gap):
    time, games = T0, []
    for _ in range(count):
        time += int(R.expovariate(1 / gap) * DAY)
        games.append(make_game(R, time, strength))
    return games


def uncounted(R, time):
    """One of each kind of game that doesn't count."""
    def but(**changes): return make_game(R, time, 1200, **changes)
    stockfish = but()
    stockfish["white" if stockfish["white"] else "black"] = {"engine": "stockfish-19"}
    return [stockfish, but(log="e2e4 e7e5"), but(log="e2e4 e7e5 <2 d2d4 1-0:resignation"), but(aids=[2]),
            but(start="4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"), but(**{"del": {"on": True, "at": [time + 5, "k7q2m4xa"], "seen": "67fb6d3c7b1c9d62"}}),
            {"v": 1, "id": f"{R.getrandbits(128):032x}", "of": None, "gone": True, "del": {"on": True, "at": [time, "k7q2m4xa"], "seen": "0"}}]


class Days:
    """The day records of both devices."""
    def __init__(self, R): self.R, self.records = R, {}

    def add(self, time, value, device=None):
        name, hours = device or self.R.choice(DEVICES)
        date = (datetime.datetime(1970, 1, 1) + datetime.timedelta(milliseconds=time, hours=hours)).date().isoformat()
        record = self.records.setdefault((name, date), {"v": 1, "device": name, "day": date, "e": {}})
        record["e"][f"{self.R.getrandbits(48):012x}"] = [value, [time, name]]


def make_puzzles(R, days, count, strength):
    """Tries on both devices, with returned puzzles, some from your own games, and some solved on both devices."""
    pool, patterns, time, missed, done = {}, {}, T0 + 5_000, [], []
    for _ in range(count):
        time += R.choice([40_000, 90_000, 400_000]) if R.random() < 0.85 else int(R.expovariate(1 / 1.5) * DAY)
        x = R.random()
        if x < 0.1 and missed: puzzle, how = R.choice(missed), "again"
        elif x < 0.15: puzzle, how = f"{R.getrandbits(128):032x}:{R.randrange(9, 80)}", "own"
        elif x < 0.18 and done: puzzle, how = R.choice(done), "session"
        else:
            puzzle, how = "".join(R.choice("abcdefghijkABCDEFGH01234") for _ in range(5)), R.choice(["session"] * 6 + ["daily"])
            pool[puzzle] = (int(R.gauss(strength - 120, 90)), R.randrange(75, 110))
            patterns[puzzle] = sorted(R.sample(PATTERNS, R.choice([0, 1, 1, 1, 2])))
        rating, deviation = pool.get(puzzle, (None, None))
        ok = R.random() < 1 / (1 + 10 ** (((rating or strength) - strength) / 400))
        if not ok and how != "own": missed.append(puzzle)
        if how == "session": done.append(puzzle)
        days.add(time, {"t": "try", "p": puzzle, "r": rating, "rd": deviation, "ok": ok, "wrong": None if ok else "g5f7",
                        "ms": R.randrange(4_000, 90_000), "how": how})
    return patterns


def chess_com(rating, pool="rapid"):
    return {"t": "rating", "site": "chess.com", "pool": pool, "r": rating}


def damage(R, games, days):
    """Damage that must not change anything beside it."""
    time = T0 + 20 * DAY
    games += [make_game(R, time, 1200, notes={}), make_game(R, time, 1200, log="1-0:resignation"),
              make_game(R, time, 1200, log="e2e4 e7e5 7-0:resignation"), make_game(R, 0, 1200, played=None)]
    good = {"t": "try", "p": "zzzz1", "r": 1100, "rd": 80, "ok": True, "wrong": None, "ms": 5, "how": "session"}
    for change in ({"how": "later"}, {"ok": None}, {"p": ""}, {"r": 90_000}, {"rd": None}, {"r": "1100"}):
        days.add(time, {**good, "p": f"z{R.getrandbits(20):05x}", **change})
    days.add(time, {"t": "from a newer app", "x": [1]})
    days.add(time + 9 * DAY, chess_com(77_777))
    days.add(-5, good)
    record = next(iter(days.records.values()))
    record["e"]["broken1"], record["e"]["broken2"], record["e"]["broken3"] = None, [good], "text"


def histories():
    R = random.Random(10)
    yield "nothing yet", [], [], {}

    days = Days(R)
    patterns = make_puzzles(R, days, 12, 900)
    yield "a first week, nine games", make_games(R, 9, 950, 0.5) + uncounted(R, T0 + DAY), list(days.records.values()), patterns

    days = Days(R)
    days.add(T0 + 10, {"t": "start", "r": 1000}); days.add(T0 + 2 * DAY, {"t": "start", "r": 1500})
    days.add(T0 + DAY, chess_com(1300)); days.add(T0 + 30 * DAY, chess_com(1420)); days.add(T0 + 40 * DAY, chess_com(990, "blitz"))
    patterns = make_puzzles(R, days, 420, 1350)
    yield "a season, corrected upwards", make_games(R, 45, 1150, 2) + uncounted(R, T0 + 9 * DAY), list(days.records.values()), patterns

    days = Days(R)
    days.add(T0 + DAY, chess_com(700))
    patterns = make_puzzles(R, days, 60, 800)
    yield "ten games, corrected downwards", make_games(R, 10, 1100, 1), list(days.records.values()), patterns

    days = Days(R)
    days.add(T0 + DAY, chess_com(1700)); days.add(T0 + 3 * DAY, chess_com(None))
    patterns = make_puzzles(R, days, 90, 1600)
    yield "a cleared rating and long breaks", make_games(R, 14, 1600, 60), list(days.records.values()), patterns

    days = Days(R)
    days.add(T0 + DAY, chess_com(1250))
    patterns, games = make_puzzles(R, days, 150, 1200), make_games(R, 20, 1200, 2)
    damage(R, games, days)
    yield "damaged records", games, list(days.records.values()), patterns


cases = [{"name": name, "games": games, "days": days, "patterns": patterns, "expected": figures(games, days, patterns)}
         for name, games, days, patterns in histories()]
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(json.dumps(cases, separators=(",", ":")) + "\n")
for case in cases:
    e = case["expected"]
    print(f"{case['name']}: {e['games']} games, {e['rating']:.1f} ± {e['deviation']:.1f}, shift {e['shift']:.1f}, range {e['range']}, "
          f"suggested {e['suggested']}, puzzles {e['puzzleRating']}, {len(e['curve'])} points, {len(e['practised'])} days, {len(e['themes'])} themes")
