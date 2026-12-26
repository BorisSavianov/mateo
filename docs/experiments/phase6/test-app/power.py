# Reads battery use, brightness and heat from a Power Profiler recording. usage: power.py <trace>
import subprocess, sys, xml.etree.ElementTree as E
def table(s):
    x = subprocess.run(['xcrun', 'xctrace', 'export', '--input', sys.argv[1], '--xpath', f'/trace-toc/run[@number="1"]/data/table[@schema="{s}"]'], capture_output=True, text=True).stdout; r = E.fromstring(x); ids = {e.get('id'): e for e in r.iter() if e.get('id')}; g = lambda e: ids[e.get('ref')] if e.get('ref') else e
    return [c.findtext('mnemonic') for c in r.iter('col')], [[(g(c).get('fmt') or g(c).text or '', g(c).text or '') for c in w] for w in r.iter('row')]
for s in ('DeviceChargingState', 'DisplayBrightnessLevel', 'SystemPowerLevel', 'SystemPowerUsageLevel', 'ProcessSubsystemPowerImpact', 'device-thermal-state-intervals'):
    cols, rows = table(s); print(s, len(rows), cols)
    for w in rows[:6] + ([['…']] if len(rows) > 9 else []) + rows[-3:] * (len(rows) > 6): print('   ', [a[0] if isinstance(a, tuple) else a for a in w])
