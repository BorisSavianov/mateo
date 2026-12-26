import sys; sys.path.insert(0, sys.argv[1]); import syncsim as S
from multiprocessing import Pool
nd, n, wants = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
def f(a): return a, S.history(a)
if __name__ == '__main__':
    left = set(wants)
    with Pool(3) as P:
        for st in range(8, 61, 4):
            found = {}
            for a, r in P.imap_unordered(f, [(s, None, st, nd) for s in range(n)], chunksize=200):
                for w in left & set(r[1]): found.setdefault(w, []).append(a[0])
            for w in found: print(w, 'steps', st, 'seeds', sorted(found[w])[:4]); left.discard(w)
            if not left: break
    print('not found:', left)
