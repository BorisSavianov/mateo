import json, sys, re
try: d = json.load(sys.stdin)
except Exception as e: print('no page', e); sys.exit()
out = []
def walk(x):
    if isinstance(x, dict):
        if x.get('type') == 'text' and 'text' in x: out.append(x['text'])
        elif x.get('type') == 'codeVoice': out.append(x['code'])
        elif x.get('type') == 'reference': out.append((d.get('references', {}).get(x.get('identifier'), {}) or {}).get('title', ''))
        else: [walk(v) for v in x.values()]
    elif isinstance(x, list): [walk(v) for v in x]
walk(d.get('abstract', [])); walk(d.get('primaryContentSections', [])); t = ' '.join(out)
for w in sys.argv[1:]:
    for m in list(re.finditer(w, t))[:4]: print(f'[{w}]', t[max(0, m.start() - 260):m.end() + 260].strip()); print()
