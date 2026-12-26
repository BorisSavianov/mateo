# Real rapid games that carry Lichess's own full engine scores: slips per game, missed wins under several rules, and the score at which people resign.
import pickle, sys, math, collections, statistics as st
def cp(e):
    if e is None: return None
    if e.startswith('#'): return -1000 if '-' in e else 1000
    return max(-1000, min(1000, round(float(e) * 100)))
def win(c): return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1)
G = [g for g in pickle.load(open(sys.argv[1], 'rb')) if g['e'] and not g['bot'] and len(g['s']) >= 20 and abs(g['w'] - g['b']) <= 200 and g['k'] in 'RC']
print(len(G), 'games with scores')
for lo, hi, name in [(800, 1280, 'below 800'), (1280, 1430, '800-1000'), (1430, 1580, '1000-1200'), (1580, 1790, '1200-1500'), (1790, 2015, '1500-1800')]:
    S = [g for g in G if lo <= (g['w'] + g['b']) / 2 < hi]; L = collections.Counter(); moves = 0; resign = []; miss = collections.Counter(); lens = []; flips = 0; ok = 0; dec = collections.Counter()
    for g in S:
        E = [cp(x) for x in g['e']]; n = len(E)
        if n and E[-1] is None: E[-1] = 1000 if (n % 2 == 1) else -1000       # last move mates
        if any(x is None for x in E): continue
        ok += 1; lens.append(n); W = [win(18)] + [win(x) for x in E]                      # White's chance before each move
        for i in range(n):
            me = W[i] if i % 2 == 0 else 100 - W[i]; after = W[i + 1] if i % 2 == 0 else 100 - W[i + 1]; d = max(0, me - after); moves += 1
            lab = 'blunder' if d >= 15 else 'mistake' if d >= 10 else 'inaccuracy' if d >= 5 else None
            if lab: L[lab] += 1
            prev = (100 - W[i - 1] if i % 2 == 1 else W[i - 1]) if i else 50          # my chance before the opponent's last move
            if i % 2 == 1: prev = 100 - W[i - 1]
            else: prev = W[i - 1] if i else 50
            if d >= 10:
                if me >= 75 and after >= 40: miss['had 75, still 40+'] += 1
                if me >= 75 and after >= 40 and me - prev >= 10: miss['...and the opponent had just slipped by 10+'] += 1
                if me >= 75 and after >= 40 and me - prev >= 10 and after >= prev - 5: miss['...and no worse than before that slip'] += 1
                if me - prev >= 10 and after >= prev - 5: miss['any chance given back, no worse than before'] += 1
            if me >= 95 or me <= 5: dec['moves in decided positions'] += 1; dec['slips there'] += d >= 5
        if g['r'] != '1/2-1/2' and g['t'] == 'Normal' and not g['s'][-1].endswith('#'):
            c = W[-1] if g['r'] == '0-1' else 100 - W[-1]; resign.append((c, n))           # loser's chance at the end
    if not ok: continue
    r = sorted(c for c, _ in resign); q = lambda p: r[int(p * (len(r) - 1))]
    print(f"\n{name} (Lichess rapid {lo}-{hi}): {ok} games, {st.mean(lens)/2:.0f} moves on average, middle {st.median(lens)/2:.0f}, longest {max(lens)/2:.0f}")
    print('  per player and game: ' + ', '.join(f'{k} {L[k]/ok/2:.1f}' for k in ('inaccuracy', 'mistake', 'blunder')), f"| flagged {100*sum(L.values())/moves:.0f}% of moves | {100*dec['moves in decided positions']/moves:.0f}% of moves in decided positions (above 95 or below 5), {dec['slips there']} slips there")
    print('  missed wins per player and game: ' + '; '.join(f'{k}: {v/ok/2:.2f}' for k, v in miss.items()))
    print(f"  resigned games {len(r)} ({100*len(r)/ok:.0f}%): loser's winning chance when resigning, middle {q(.5):.0f}, a quarter below {q(.25):.0f}, a quarter above {q(.75):.0f}, a tenth above {q(.9):.0f}")
