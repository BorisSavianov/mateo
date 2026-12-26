# The quiet strength estimate: same formula as the puzzle rating, one "attempt" per counted game. How wide is the range, and how often is it right?
import math, random, statistics as S
Q = math.log(10) / 400
def step(r, rd, p, d, s, floor=75):
    g = 1 / math.sqrt(1 + 3 * Q * Q * d * d / math.pi ** 2); E = 1 / (1 + 10 ** (-g * (r - p) / 400)); D = 1 / rd ** 2 + Q * Q * g * g * E * (1 - E)
    return r + Q / D * g * (s - E), max(floor, math.sqrt(1 / D))
R = random.Random(5); N = 4000
for label_sd in (0, 100):
    for games in (5, 10, 20, 40):
        err, wid, hit, err2 = [], [], 0, []
        for _ in range(N):
            true = R.gauss(1000, 150); shift = R.gauss(0, 150); r, rd = 1000, 350         # shift: all labels are off by the same amount
            for _ in range(games):
                lab = round((r + R.gauss(0, 60)) / 50) * 50; opp = lab + shift + R.gauss(0, label_sd); win = 1 / (1 + 10 ** ((opp - true) / 400)); x = R.random(); s = 1 if x < win - .04 else .5 if x < win + .04 else 0
                r, rd = step(r, rd, lab, 100, s)
            base = true - shift; err.append(abs(r - base)); wid.append(rd); hit += abs(r - base) <= rd
            c = true + R.gauss(0, 75); w = 150 ** 2 / (150 ** 2 + rd ** 2 + 75 ** 2); est = w * (c - r); err2.append((abs(shift), abs(shift - est)))
        print(f"each label off by {label_sd:3}  games {games:2}: typical miss {S.median(err):4.0f}, range ± {S.mean(wid):3.0f} right in {100*hit/N:3.0f}%;  labels off by {S.mean(a for a,_ in err2):4.0f} on average, {S.mean(b for _,b in err2):4.0f} after using your rating")
