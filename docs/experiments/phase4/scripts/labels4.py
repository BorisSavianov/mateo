# Same label test, but searching the way the app would: four threads, 300k per position, straight through the game
import json, subprocess, sys, math, glob
def cp(x): return (1000 if x['v'] > 0 else -1000) if x['k'] == 'mate' else max(-1000, min(1000, x['v']))
def win(c): return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1)
def label(d): return 0 if d < 5 else 1 if d < 10 else 2 if d < 15 else 3
p = subprocess.Popen([sys.argv[1] + '/stockfish'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, cwd=sys.argv[1], bufsize=1)
def say(s): p.stdin.write(s + '\n'); p.stdin.flush()
def until(w):
    last = None
    while True:
        l = p.stdout.readline()
        if l.startswith('info') and ' score ' in l and ' pv ' in l and 'bound' not in l: last = l.split()
        if l.startswith(w): return l.split(), last
say('uci'); until('uciok'); say('setoption name Threads value 4'); say('setoption name Hash value 64'); say(f'setoption name EvalFile value {sys.argv[2]}'); say('isready'); until('readyok')
N = int(sys.argv[3]); n = same = far = fine = serious = 0
for f in sorted(glob.glob(sys.argv[1] + '/budget-*.json')):
    d = json.load(open(f)); R = d['rows']; Q = []; say('ucinewgame'); say('isready'); until('readyok')
    for r in R:
        say('position fen ' + r['fen']); say(f'go nodes {N}'); b, i = until('bestmove')
        if i is None: Q.append(None); continue
        k = i.index('score'); Q.append({'k': i[k + 1], 'v': int(i[k + 2]), 'm': b[1]})
    for i in range(len(R) - 1):
        a, z, A, Z = Q[i], Q[i + 1], R[i]['one']['3000000'], R[i + 1]['one']['3000000']
        if None in (a, z, A, Z): continue
        def loss(x, y): return 0 if x['m'] == d['moves'][i] else max(0, win(cp(x)) - (100 - win(cp(y))))
        l, L = label(loss(a, z)), label(loss(A, Z)); n += 1; same += l == L; far += abs(l - L) >= 2; serious += L >= 2; fine += L >= 2 and l == 0
say('quit'); print(f'{N:,} with 4 threads: {n} moves, same label {100*same/n:.1f}%, two or more steps off {far}, mistakes or blunders called fine {fine} of {serious}')
