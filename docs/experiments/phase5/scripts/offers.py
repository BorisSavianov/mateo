# Every draw offer written in the real games: the position, whose offer, and what came of it
import pickle, json, sys, chess, collections
from multiprocessing import Pool
V = {1: 1, 2: 3, 3: 3, 4: 5, 5: 9, 6: 0}
def one(g):
    b = chess.Board(); F = [b.fen()]
    try:
        for s in g['s']: b.push_san(s); F.append(b.fen())
    except ValueError: return []
    n = len(g['s']); end = b.is_game_over(); R = []; last = None
    for k, (i, c) in enumerate(g['o']):
        if last and last['c'] == c and i - last['i'] <= 2: last['i'] = i; last['f'] = F[i]; last['again'] = last.get('again', 0) + 1; acc = (g['r'] == '1/2-1/2' and not end and g['t'] == 'Normal' and n - i <= 1); last['acc'] = acc; continue
        x = chess.Board(F[i]); acc = (g['r'] == '1/2-1/2' and not end and g['t'] == 'Normal' and n - i <= 1)
        last = dict(id=g['id'], k=g['k'], me=g['w'] if c == 'w' else g['b'], op=g['b'] if c == 'w' else g['w'], c=c, i=i, n=n, f=F[i], acc=acc, r=g['r'], pieces=len(x.piece_map()), lead=sum(V[p.piece_type] * (1 if (p.color == chess.WHITE) == (c == 'w') else -1) for p in x.piece_map().values()), clock=[g['c'][i - 1] if i else None, g['c'][i - 2] if i > 1 else None]); R.append(last)
    return R
if __name__ == '__main__':
    G = [g for g in pickle.load(open(sys.argv[1], 'rb')) if g['o'] and not g['bot']]
    with Pool(6) as P: O = [o for x in P.map(one, G, chunksize=30) for o in x]
    json.dump(O, open(sys.argv[2], 'w')); print(len(G), 'games', len(O), 'offers (repeats within a move counted once)', sum(o['acc'] for o in O), 'accepted')
    for k in 'BR':
        for lo, hi in ((600, 1000), (1000, 1280), (1280, 1430), (1430, 1580), (1580, 1790), (1790, 2015), (2015, 2400)):
            S = [o for o in O if o['k'] == k and lo <= (o['me'] + o['op']) / 2 < hi]
            if S: print(k, lo, hi, len(S), f"accepted {100*sum(o['acc'] for o in S)/len(S):.0f}%", 'median move', sorted(o['i'] // 2 for o in S)[len(S) // 2])
