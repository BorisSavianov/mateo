# Runs one test of the throwaway app on the iPhone and keeps its lines. usage: dev.py <log> <seconds allowed> <test arguments...>
import json, subprocess, sys, tempfile, os, re, time
log, limit, args = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
def phone():
    f = tempfile.mktemp(suffix='.json'); subprocess.run(['xcrun', 'devicectl', 'list', 'devices', '--json-output', f], capture_output=True); d = json.load(open(f))['result']['devices']; os.remove(f)
    return next(x for x in d if x['hardwareProperties'].get('productType') == 'iPhone17,3')
p = phone(); ident = p['identifier']; hide = lambda s: re.sub(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f-]{16,}', '<id>', s)
if args[0] == 'state': c = p['connectionProperties']; print('connection', c.get('transportType'), '| tunnel', c.get('tunnelState'), '| developer mode', p['deviceProperties'].get('developerModeStatus'), '| lock', p['deviceProperties'].get('bootState')); sys.exit()
if args[0] == 'install': r = subprocess.run(['xcrun', 'devicectl', 'device', 'install', 'app', '--device', ident, args[1]], capture_output=True, text=True, timeout=limit); print(hide(r.stdout[-300:] + r.stderr[-900:])); sys.exit(r.returncode)
if args[0] == 'remove': r = subprocess.run(['xcrun', 'devicectl', 'device', 'uninstall', 'app', '--device', ident, 'test.bench.throwaway'], capture_output=True, text=True, timeout=limit); print(hide(r.stdout[-300:] + r.stderr[-500:])); sys.exit(r.returncode)
if args[0] == 'fetch': r = subprocess.run(['xcrun', 'devicectl', 'device', 'copy', 'from', '--device', ident, '--domain-type', 'appDataContainer', '--domain-identifier', 'test.bench.throwaway', '--source', 'Documents/bench-log.txt', '--destination', args[1]], capture_output=True, text=True, timeout=limit); print(hide(r.stdout[-200:] + r.stderr[-500:])); sys.exit(r.returncode)
con = [] if args[0] == 'detached' else ['--console']; args = args[1:] if args[0] == 'detached' else args; t = time.time()
try: r = subprocess.run(['xcrun', 'devicectl', 'device', 'process', 'launch', *con, '--terminate-existing', '--device', ident, 'test.bench.throwaway', '--', *args], capture_output=True, text=True, timeout=limit); out = r.stdout + r.stderr
except subprocess.TimeoutExpired as e: out = (e.stdout or b'').decode() + '\nTIMED OUT'
keep = [hide(l) for l in out.split('\n') if l.startswith(('R|', 'BEGIN', 'END')) or 'rror' in l or 'TIMED' in l or 'fatal' in l.lower() or 'ocked' in l]
print('\n'.join(keep) or hide(out[-600:])); open(log, 'a').write(f'## {" ".join(args)} ({time.time()-t:.0f} s)\n' + '\n'.join(keep) + '\n')
