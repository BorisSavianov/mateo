# Real games: how they end, by rating. And how a side that is far ahead (five pawns or more for six half-moves) finishes.
import pickle, sys, random, collections, chess
from multiprocessing import Pool
V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def lead(b): return sum(V[t] * (len(b.pieces(t, True)) - len(b.pieces(t, False))) for t in V)
def one(g):
    b = chess.Board(); far, sg, side, reps, rep3, max50 = 0, None, None, collections.Counter(), False, 0
    reps[b._transposition_key()] += 1
    try:
        for s in g['s']:
            b.push_san(s); d = lead(b); far = far + 1 if abs(d) >= 5 and sg == (d > 0) else int(abs(d) >= 5); sg = d > 0
            if far >= 6 and side is None: side = d > 0
            k = b._transposition_key(); reps[k] += 1; rep3 = rep3 or reps[k] >= 3; max50 = max(max50, b.halfmove_clock)
    except Exception as e: return None
    end = 'mate' if b.is_checkmate() else 'stalemate' if b.is_stalemate() else 'insufficient' if b.is_insufficient_material() else None
    if g['r'] == '1/2-1/2' and end is None:
        end = 'time, no material' if g['t'] == 'Time forfeit' else 'repetition' if reps[b._transposition_key()] >= 3 else 'fifty' if b.halfmove_clock >= 100 else 'agreed'
    if end is None: end = 'time' if g['t'] == 'Time forfeit' else 'abandoned' if g['t'] == 'Abandoned' else 'resigned'
    w = {'1-0': True, '0-1': False}.get(g['r']); return dict(end=end, w=w, side=side, lead=lead(b), n=len(g['s']), rep3=rep3, fifty=max50 >= 100, pieces=len(b.piece_map()))
if __name__ == '__main__':
    G = [g for g in pickle.load(open(sys.argv[1], 'rb')) if not g['bot'] and len(g['s']) >= 10 and abs(g['w'] - g['b']) <= 200]; random.seed(5); random.shuffle(G); N = int(sys.argv[2])
    B = [('B', 700, 900), ('B', 1100, 1300), ('B', 1700, 1900), ('R', 1000, 1280), ('R', 1280, 1430), ('R', 1430, 1580), ('R', 1580, 1790), ('R', 1790, 2015)]
    with Pool(8) as p:
        for k, lo, hi in B:
            S = [g for g in G if g['k'] == k and lo <= (g['w'] + g['b']) / 2 < hi][:N]; R = [r for r in p.map(one, S, chunksize=50) if r]; n = len(R); c = collections.Counter(r['end'] for r in R)
            print(f"\n{'blitz' if k=='B' else 'rapid'} {lo}-{hi}: {n} games. " + ', '.join(f'{a} {100*x/n:.1f}%' for a, x in c.most_common()))
            A = [r for r in R if r['side'] is not None]; w = sum(r['w'] == r['side'] for r in A); l = sum(r['w'] is not None and r['w'] != r['side'] for r in A); d = collections.Counter(r['end'] for r in A if r['w'] is None); lt = collections.Counter(r['end'] for r in A if r['w'] is not None and r['w'] != r['side'])
            print(f"   far ahead in {len(A)}: won {100*w/len(A):.1f}%, lost {100*l/len(A):.1f}% {dict(lt)}, drew {100*(len(A)-w-l)/len(A):.1f}% {dict(d)}; stalemate in {100*d['stalemate']/len(A):.2f}%")
            M = [r for r in A if r['end'] in ('mate', 'stalemate') ]; print(f"   of those played out to mate or stalemate: stalemate {100*sum(r['end']=='stalemate' for r in M)/max(1,len(M)):.1f}% of {len(M)}; reached a third repetition and played on: {sum(r['rep3'] and r['end']!='repetition' for r in R)}, passed fifty moves and played on: {sum(r['fifty'] and r['end']!='fifty' for r in R)}")
