import sys; sys.path.insert(0, sys.argv[1]); import link
def tell(w, m, i):
    print('  Mac   ', m.log[-6:], m.live, m.link, 'conn', w.conn, w.up); print('  iPhone', i.log[-6:], i.live, i.link)
    k = next((j for j, x in enumerate(w.trace) if len(x) > 3 and x[2] == 'makes' and str(x[3]) == 'end:agreed'), len(w.trace)); print('   offers', {a: (b[0], len(b[1])) for a, b in w.offers.items() if a not in ('accepted', 'agreed')} , [(a, b, len(c)) for a, b, c in w.offers.get('accepted', [])])
    for x in w.trace[max(0, k - int(sys.argv[3])):k + 3]: print('   ', x)
for s in sys.argv[4:]: print(link.play((int(s), None if sys.argv[2] == 'none' else sys.argv[2], 6), tell)[:2])
