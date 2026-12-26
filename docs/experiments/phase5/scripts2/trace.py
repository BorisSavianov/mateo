# find the shortest history that goes wrong in a given way, and print it
import sys, json; from sim import *
nd, n, F, want = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3] if sys.argv[3] != 'none' else None, sys.argv[4]
def f(a): return a, history(a)
if __name__ == '__main__':
    hit = None
    with Pool(3) as P:
        for st in range(6, 61, 4):
            hits = sorted(a[0] for a, r in P.imap_unordered(f, [(s, F, st, nd) for s in range(n)], chunksize=200) if want in r[1])
            if hits: hit = (hits[0], st); break
    print(want, hit)
    if hit:
        def say(*a): print(' '.join(json.dumps(x, separators=(',', ':')) if isinstance(x, dict) else str(x) for x in a)[:420])
        print(history((hit[0], F, hit[1], nd), say))
