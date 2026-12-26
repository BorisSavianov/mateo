# Average battery use of a Power Profiler recording, leaving out the start and end. usage: power2.py <trace> [skip start] [skip end]
import subprocess, sys, xml.etree.ElementTree as E, re
def table(s):
    x = subprocess.run(['xcrun', 'xctrace', 'export', '--input', sys.argv[1], '--xpath', f'/trace-toc/run[@number="1"]/data/table[@schema="{s}"]'], capture_output=True, text=True).stdout; r = E.fromstring(x); ids = {e.get('id'): e for e in r.iter() if e.get('id')}; g = lambda e: ids[e.get('ref')] if e.get('ref') else e
    return [c.findtext('mnemonic') for c in r.iter('col')], [[(g(c).get('fmt') or g(c).text or '', g(c).text or '') for c in w] for w in r.iter('row')]
c, rows = table('SystemPowerLevel'); a, b = (int(x) for x in (sys.argv[2:4] or (10, 5))); v = [(int(w[0][1]) / 1e9, int(w[1][1]) / 1e9, float(re.match(r'[\d.,]+', w[2][0]).group().replace(',', '.'))) for w in rows if re.match(r'[\d.]', w[2][0])]
end = v[-1][0]; k = [x for x in v if a <= x[0] <= end - b]; t = sum(x[1] for x in k); m = sum(x[1] * x[2] for x in k) / t; s = sorted(x[2] for x in k); print(f'{sys.argv[1].split("/")[-1]}: {t:.0f} s counted, average {m:.1f}% an hour (middle second {s[len(s)//2]:.1f}, lowest {s[0]:.1f}, highest {s[-1]:.1f}), brightness {rows[len(rows)//2][3][0]}')
if t > 240:
    for q in range(0, int(end), 60): z = [x[2] for x in k if q <= x[0] < q + 60]; print(f'   minute {q//60 + 1}: {sum(z)/len(z):.1f}% an hour' if z else '')
for w in table('device-thermal-state-intervals')[1]: print('   heat', w[0][0], w[1][0], w[3][0])
