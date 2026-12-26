import link2 as L, sys
from multiprocessing import Pool
def one(k): r = L.play((k, None, 6)); return k, r[3].get('second versions', 0), r[1]
if __name__ == '__main__':
    with Pool(8) as p: K = [k for k, n, b in p.imap(one, range(100000), 100) if n]
    print(K)
    for k in K[:4]:
        def tell(w, m, i):
            c = w.copies[0]; t = next(x for x in w.trace if x[2] == 'official' and x[0] >= 0 and True)
            print('---', k, 'Mac final', m.log[:3], len(m.log), 'copy', len(c)); n = next((j for j, (x, y) in enumerate(zip(m.log, c)) if x != y), min(len(m.log), len(c))); print('  part at', n, '| game goes on', m.log[n:n + 4], '| second version', c[n:], '| lost by power', w.lostbypower)
            es = set(m.log[max(0, n - 1):n + 2]) | set(c[max(0, n - 1):]); [print('  ', x) for x in w.trace if any(str(e) in map(str, x) for e in es) or (x[2] in ('restarts', 'stops') and any(abs(x[0] - y[0]) < 9000 for y in w.trace if any(str(e) in map(str, y) for e in c[n:])))][:0]
            T = [x for x in w.trace if any(e in x for e in c[n:] + m.log[n:n + 1])]; lo, hi = T[0][0] - 3000, T[-1][0] + 3000; [print('  ', x) for x in w.trace if lo <= x[0] <= hi][:0]; [print('  ', str(x)[:170]) for x in w.trace if lo <= x[0] <= hi][:40]
        L.play((k, None, 6), tell)
