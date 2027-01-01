"""How many games it takes to show that a habit faded (docs/plans/chess-roadmap-v2.md, section 3).

The unit is a game in which the habit occurred at least once. Fisher's exact test, one-sided, compares the share
of such games before and after. Run: python3 power.py
"""
import math
import random
from functools import lru_cache

random.seed(1)
RUNS = 20_000


@lru_cache(maxsize=None)
def p_value(a, n, b, m):
    """The chance of b or fewer of m later games, if a of n earlier ones came from the same share."""
    hits, total = a + b, math.comb(n + m, a + b)
    return sum(math.comb(m, k) * math.comb(n, hits - k) for k in range(max(0, hits - n), b + 1)) / total


def count(n, share):
    return sum(random.random() < share for _ in range(n))


def passes(share, factor, n, m, level=0.05):
    return sum(p_value(count(n, share), n, count(m, share * factor), m) < level for _ in range(RUNS)) / RUNS


if __name__ == "__main__":
    print("share of games | before, after | unchanged | a third rarer | halved")
    for share in (0.2, 0.3, 0.4, 0.5):
        for n, m in ((30, 30), (100, 60), (200, 60), (100, 100)):
            print(f"{share:.0%} | {n}, {m} | " + " | ".join(f"{passes(share, f, n, m):.0%}" for f in (1, 2 / 3, 1 / 2)))
    better = 0
    for _ in range(RUNS):
        better += count(100, 0.3) < max(count(100, 0.3) for _ in range(5))
    print(f"The worst of five equal, unchanged habits looks better in the next 100 games: {better / RUNS:.0%}")
