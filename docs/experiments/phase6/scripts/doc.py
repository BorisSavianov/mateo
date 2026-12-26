# Prints sentences of Apple documentation pages that contain given words. usage: doc.py <path> <regex>
import json, re, subprocess, sys
t = subprocess.run(['curl', '-s', '-m', '25', '-A', 'curl/8', f'https://developer.apple.com/tutorials/data/documentation/{sys.argv[1]}.json'], capture_output=True, text=True).stdout
def walk(x):
    if isinstance(x, dict):
        if x.get('type') == 'text': return x['text']
        if x.get('type') == 'codeVoice': return x['code']
        if x.get('type') == 'reference': return x.get('identifier', '').split('/')[-1]
        s = ''.join(walk(v) for k, v in x.items() if k in ('primaryContentSections', 'content', 'inlineContent', 'items', 'rows', 'sections', 'abstract', 'header')); return s + ('\n' if x.get('type') in ('paragraph', 'heading', 'listItem', 'row') else '')
    if isinstance(x, list): return ' '.join(walk(v) for v in x) if x and isinstance(x[0], list) else ''.join(walk(v) for v in x)
    return ''
try: d = json.loads(t)
except Exception: print('unreadable:', t[:120]); sys.exit()
b = walk({k: d[k] for k in ('abstract', 'primaryContentSections') if k in d}); hits = [l.strip() for l in b.split('\n') if re.search(sys.argv[2], l, re.I)]
print(f'== {sys.argv[1]} ({len(b)} characters)'); print('\n'.join('  ' + h[:480] for h in hits[:7]) or '  nothing')
