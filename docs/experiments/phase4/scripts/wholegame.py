# Time a whole-game review: first pass 300k per position, second pass 1M with three lines on the key moments
import json, subprocess, sys, time
g = [json.load(open(f'{sys.argv[1]}/budget-{i}.json')) for i in range(8)]
print('rows per game', [len(d['rows']) for d in g], 'moves', [len(d['moves']) for d in g], 'rows without a score', sum(any(v is None for v in r['one'].values()) for d in g for r in d['rows']))
d = max(g, key=lambda d: len(d['rows'])); F = [r['fen'] for r in d['rows']]
for th in (1, 2, 4):
    p = subprocess.Popen([sys.argv[1] + '/stockfish'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, cwd=sys.argv[1], bufsize=1)
    say = lambda s: (p.stdin.write(s + '\n'), p.stdin.flush())
    def until(w):
        while True:
            l = p.stdout.readline()
            if l.startswith(w): return l
    say('uci'); until('uciok'); say(f'setoption name Threads value {th}'); say('setoption name Hash value 64'); 
    if len(sys.argv) > 2: say(f'setoption name EvalFile value {sys.argv[2]}')
    say('isready'); until('readyok'); say('position startpos'); say('go nodes 1000'); until('bestmove')
    t = time.perf_counter()
    for f in F: say('position fen ' + f); say('go nodes 300000'); until('bestmove')
    a = time.perf_counter() - t; say('setoption name MultiPV value 3'); say('isready'); until('readyok'); t = time.perf_counter()
    for f in F[::max(1, len(F) // 10)][:10]: say('position fen ' + f); say('go nodes 1000000'); until('bestmove')
    b = time.perf_counter() - t; say('quit'); p.wait()
    print(f'{th} thread(s): {len(F)} positions at 300k in {a:.1f} s; 10 key moments at 1M with three lines in {b:.1f} s; together {a+b:.1f} s')
