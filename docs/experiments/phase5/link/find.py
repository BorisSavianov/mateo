import sys; sys.path.insert(0, sys.argv[1]); import link
from multiprocessing import Pool
if __name__ == '__main__':
    with Pool(4) as p: out = p.map(link.play, [(k, None, 6) for k in range(int(sys.argv[2]), int(sys.argv[3]))], 100)
    bad = [(o[0], o[1], o[5]) for o in out if o[1]]; print(len(out), 'games', len(bad), bad[:6])
