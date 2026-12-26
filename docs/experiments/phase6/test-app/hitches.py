# Counts late frames in an Instruments recording. usage: hitches.py <trace>
import subprocess, sys, xml.etree.ElementTree as E
def table(s):
    x = subprocess.run(['xcrun', 'xctrace', 'export', '--input', sys.argv[1], '--xpath', f'/trace-toc/run[@number="1"]/data/table[@schema="{s}"]'], capture_output=True, text=True).stdout; r = E.fromstring(x); ids = {e.get('id'): e for e in r.iter() if e.get('id')}; g = lambda e: ids[e.get('ref')] if e.get('ref') else e
    cols = [c.findtext('mnemonic') for c in r.iter('col')]; return cols, [[(g(c).get('fmt') or g(c).text or '', g(c).text or '') for c in w] for w in r.iter('row')]
for s in ('hitches', 'potential-hangs', 'hitches-frame-lifetimes', 'hitches-updates', 'hitches-renders', 'hitches-gpu'):
    cols, rows = table(s); print(s, len(rows), 'rows', cols)
    if s in ('hitches', 'potential-hangs'):
        for w in rows[:12]: print('   ', [a for a, _ in w])
    elif 'duration' in cols and rows:
        i = cols.index('duration'); d = sorted(int(w[i][1]) / 1e6 for w in rows if w[i][1].isdigit()); print(f'    duration: middle {d[len(d)//2]:.2f} ms, 95 of 100 under {d[len(d)*95//100]:.2f}, longest {d[-1]:.2f}')
