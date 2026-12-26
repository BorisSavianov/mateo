# How much extra work do returning puzzles make? Ten new puzzles a day, 70 in 100 solved the first time; a returning one is solved 75 to 90 in 100.
import random, sys
def run(gaps, need_reset, days=240, again=(.75, .85, .9)):
    random.seed(1); due = {}; q = []; load = []; back = []
    for d in range(days):
        n = 0; today = [x for x in q if x[0] <= d]; q = [x for x in q if x[0] > d]
        for _, step in today:
            n += 1
            if random.random() < again[min(step, 2)]:
                if step + 1 < len(gaps): q.append((d + gaps[step + 1], step + 1))
            else: q.append((d + gaps[0], 0 if need_reset else step))
        for _ in range(10):
            if random.random() > .7: q.append((d + gaps[0], 0))
        load.append(n)
    return sum(load[-60:]) / 60
for g in ((3,), (3, 21), (3, 14, 42)): print(g, f'days: {run(g, True):.1f} returning puzzles a day next to ten new ones')
