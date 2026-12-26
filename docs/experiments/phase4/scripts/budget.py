# For each position: one 3M-node search with the score noted at every budget on the way, plus one 1M search showing three lines.
import sys, json, subprocess, time
exe, net, games, out, g = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]); G = json.load(open(games))[g]; B = [100_000, 200_000, 300_000, 600_000, 1_000_000, 3_000_000]
p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1); say = lambda s: (p.stdin.write(s + '\n'), p.stdin.flush())
def until(w):
    L = []
    while True:
        l = p.stdout.readline().strip(); L.append(l)
        if l.startswith(w): return L
[say(x) for x in (f'setoption name EvalFile value {net}', 'setoption name Hash value 64', 'isready')]; until('readyok')
def info(l): t = l.split(); i = t.index('score'); return dict(n=int(t[t.index('nodes') + 1]), k=t[i + 1], v=int(t[i + 2]), m=t[t.index('pv') + 1], mp=int(t[t.index('multipv') + 1]), ex='bound' not in l, d=int(t[t.index('depth') + 1]), ms=int(t[t.index('time') + 1]))
R = []
for i, fen in enumerate(G['fens'][:50]):
    say('setoption name MultiPV value 1'); say('ucinewgame'); say('isready'); until('readyok'); say('position fen ' + fen); say('go nodes 3000000'); L = [info(l) for l in until('bestmove') if ' pv ' in l and 'score' in l]
    row = {}
    for b in B:
        c = [x for x in L if x['n'] <= b * 1.02 and x['ex']]; row[b] = c[-1] if c else (L[0] if L else None)
    say('setoption name MultiPV value 3'); say('ucinewgame'); say('isready'); until('readyok'); say('position fen ' + fen); say('go nodes 1000000'); M = [info(l) for l in until('bestmove') if ' pv ' in l and 'score' in l]; last = {x['mp']: x for x in M if x['ex']}
    R.append(dict(fen=fen, one=row, three=last))
say('quit'); json.dump(dict(rating=G['rating'], moves=G['moves'][:50], probs=G['probs'][:50], rows=R), open(f'{out}/budget-{g}.json', 'w'))
