# Try rules for the praise labels and for Missed win; count per player and game and print examples to judge by eye
import json, sys, collections, chess
R = json.load(open(sys.argv[1])); N = 240; show = int(sys.argv[2]) if len(sys.argv) > 2 else 6
VAL = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def per(name, S): print(f'{name:62s} {len(S):4d}  {len(S)/N:.2f} per player and game, in {len({(r["g"], r["i"] % 2) for r in S})/N*100:.0f}% of player-games')
def ex(S, k):
    for r in S[:k]: print('     ', f"g{r['g']}", f"{r['i']//2+1}{'.' if r['i']%2==0 else '...'}{r['san']}", f"before {r['before']:.0f} after {r['after']:.0f} second {r['second'] if r['second'] is None else round(r['second'])} chance {100*r['p']:.0f}% bal {r['bal'][:6]}", 'line', ' '.join(r['line'][:5]))
ok = [r for r in R if r['legal'] > 1]
near = [r for r in ok if r['isbest'] or r['loss'] < 2]
per('engine choice', [r for r in ok if r['isbest']]); per('engine choice or loses under 2', near)
def given(r, k=2):                                                               # really given: down at least k points (pawns count 1) after each of the opponent's next two moves in the engine line
    b = r['bal']; return len(b) >= 1 and b[0] <= -k and (len(b) < 3 or b[2] <= -k)
sac = [r for r in near if given(r)]; per('  of these: material really given (2+ points)', sac)
fine = [r for r in sac if r['after'] >= 50]; per('  ... not worse afterwards (50+)', fine)
need = [r for r in fine if (r['second'] is None or r['second'] < 90) and not r['check'] and not r['promo'] and not r['recap']]; per('  ... not already winning without it (second < 90), no check/promotion/recapture', need); ex(need, 12)
for lim in (.5, .3, .2, .1): per(f'  ... and a player of that level finds it less than {int(lim*100)}% of the time', [r for r in need if r['p'] < lim])
print()
only = [r for r in ok if r['isbest'] and r['second'] is not None and r['before'] - r['second'] >= 10 and not r['recap']]; per('only good move (second at least 10 worse), not a recapture', only)
for lim in (.5, .3, .2, .1): per(f'  ... found less than {int(lim*100)}% of the time', [r for r in only if r['p'] < lim])
ex([r for r in only if r['p'] < .2], show)
o2 = [r for r in only if 10 < r['before'] and r['second'] < 90 and r['p'] < .3]; per('  ... <30%, matters (before > 10, second < 90)', o2)
o3 = [r for r in o2 if r['before'] - r['second'] >= 15]; per('  ... <30%, second at least 15 worse', o3)
print()
B = {(r['g'], r['i']): r for r in R}
mw = [r for r in ok if r['before'] >= 75 and r['loss'] >= 10 and r['after'] >= 40]; per('missed win A: had 75+, lost 10+, still 40+', mw)
mw2 = [r for r in mw if (r['prevloss'] or 0) >= 10]; per('missed win B: A and the opponent had just slipped (10+)', mw2)
mw3 = [r for r in mw2 if B[(r['g'], r['i'] - 1)] and r['after'] >= 100 - B[(r['g'], r['i'] - 1)]['before'] - 5]; per('missed win C: B and no worse than before that slip (within 5)', mw3); ex(mw3, show)
mw4 = [r for r in ok if (r['prevloss'] or 0) >= 10 and r['loss'] >= 10 and r['after'] >= 100 - B[(r['g'], r['i'] - 1)]['before'] - 5 and r['before'] >= 65]; per('missed chance D: opponent slipped, you had 65+, gave it back, no worse than before', mw4)
mm = [r for r in ok if r['mate_before'] and r['mate_before'] > 0 and not (r['mate_after'] is not None and r['mate_after'] <= 0) and r['after'] < 100]; per('had a forced mate and lost it', mm); per('  ... within 3 moves', [r for r in mm if r['mate_before'] <= 3]); ex(mm, 3)
