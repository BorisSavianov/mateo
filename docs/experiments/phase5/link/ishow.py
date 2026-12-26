import sys
src = open(sys.argv[1]).read().replace("n = int(sys.argv[1])", "n = 0").replace("for F in [None] + FAULTS:", "for F in []:")
ns = {}; exec(src, ns); D = ns['Dev']; log = []
for name in ('send', 'get', 'joined', 'lost', 'boot', 'create'):
    f = getattr(D, name)
    def wrap(s, *a, _f=f, _n=name, **k):
        if hasattr(s, 'w') and not (_n == 'get' and s.link != a[0]): log.append((s.w.t, 'Mac' if s.mac else 'iPhone', _n, a[1:] if _n == 'get' else a, k, 'open', s.open, 'mine', getattr(s, 'mine', None), 'shown', getattr(s, 'shown', None)))
        return _f(s, *a, **k)
    setattr(D, name, wrap)
out = ns['play'](int(sys.argv[2]), None); print(out)
for l in log[-int(sys.argv[3]):]: print(*l)
