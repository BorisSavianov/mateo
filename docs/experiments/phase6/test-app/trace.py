# Records the test app on the iPhone with one of Apple's Instruments. usage: trace.py <template> <new output file> <seconds> <test arguments...>
import json, os, re, subprocess, sys, tempfile, time
tpl, out, secs, args = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4:]; hide = lambda s: re.sub(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f-]{16,}', '<id>', s)
assert not os.path.exists(out), 'choose a new name'
f = tempfile.mktemp(suffix='.json'); subprocess.run(['xcrun', 'devicectl', 'list', 'devices', '--json-output', f], capture_output=True); p = next(x for x in json.load(open(f))['result']['devices'] if x['hardwareProperties'].get('productType') == 'iPhone17,3')
print('connection', p['connectionProperties'].get('transportType')); here = os.path.dirname(os.path.abspath(__file__))
app = subprocess.Popen(['/usr/bin/python3', '-I', here + '/dev.py', out + '.txt', str(secs + 60), '-t', *args], stdout=subprocess.PIPE, text=True); time.sleep(3)
import itertools
for _ in range(8):
    f2 = tempfile.mktemp(suffix='.json'); subprocess.run(['xcrun', 'devicectl', 'device', 'info', 'processes', '--device', p['identifier'], '--json-output', f2], capture_output=True)
    if os.path.exists(f2) and 'Bench.app' in open(f2).read(): break
    time.sleep(1)
r = subprocess.run(['xcrun', 'xctrace', 'record', '--template', tpl, '--device', p['hardwareProperties']['udid'], '--attach', 'Bench', '--time-limit', f'{secs}s', '--output', out, '--no-prompt'], capture_output=True, text=True, timeout=secs + 80); print(hide((r.stdout + r.stderr)[-500:])); print(app.communicate(timeout=secs + 60)[0])
