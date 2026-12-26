import json, sys
O = [o for o in json.load(open(sys.argv[1])) if 1000 <= (o['me'] + o['op']) / 2 < 1790]; n = len(O)
def rule(o, worse, level, pieces, first): return o['i'] >= 2 * first and (o['maia'] <= worse or (o['maia'] <= level and o['pieces'] <= pieces))
print(n, 'offers; people accepted', f"{100*sum(o['acc'] for o in O)/n:.0f}%", '; made by the losing side (asked player 80+ on Stockfish)', f"{100*sum(o['cp'] > 376 for o in O)/n:.0f}%")
for a in ((40, 52, 12, 10), (45, 52, 12, 10), (45, 55, 12, 10), (45, 55, 14, 10), (45, 55, 12, 20), (50, 55, 12, 10)):
    Y = [o for o in O if rule(o, *a)]; bad = [o for o in Y if o['cp'] > 150]; miss = [o for o in O if not rule(o, *a) and abs(o['cp']) <= 30 and o['pieces'] <= 10 and o['i'] >= 80]
    print(a, f"accepts {100*len(Y)/n:.0f}% of offers; of these the computer was really better (1.5+ pawns) in {len(bad)}; refuses {len(miss)} of {len([o for o in O if abs(o['cp'])<=30 and o['pieces']<=10 and o['i']>=80])} dead-level late positions; people accepted {100*sum(o['acc'] for o in Y)/max(1,len(Y)):.0f}% of the ones it accepts")
D = [o for o in O if abs(o['cp']) <= 30 and o['pieces'] <= 10 and o['i'] >= 80]
import statistics as st
print('dead-level late positions: Maia-3 expected score of the player asked, spread', [round(x) for x in st.quantiles([o['maia'] for o in D], n=10)], 'share that Maia calls a draw', [round(x) for x in st.quantiles([o['pd'] for o in D], n=10)])
for o in sorted(D, key=lambda o: o['maia'])[-6:]: print('  ', o['maia'], o['pd'], o['cp'], o['f'], o['me'], o['op'])
