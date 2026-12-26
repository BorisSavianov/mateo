import json, sys, re
src = open('sim.py').read().replace("bad.append('devices differ')", "bad.append('devices differ'); print('   differ:', [(n, [r.rows.get(n, {}).get('body') for r in D]) for n in set().union(*views) if len({v.get(n) for v in views}) > 1])").replace("bad.append('deletion forgotten'); break", "bad.append('deletion forgotten'); print('   forgotten:', gid, at, who); break").replace("bad.append('deleted again'); break", "bad.append('deleted again'); print('   again:', gid, was, at); break")
ns = {'__name__': 'x'}; exec(compile(src, 'x', 'exec'), ns); out = []
def say(*a): out.append(' '.join(json.dumps(x, separators=(',', ':')) if isinstance(x, dict) else str(x) for x in a))
print(ns['history']((int(sys.argv[1]), None, 60, int(sys.argv[2])), say)); key = sys.argv[3]
for l in out:
    if ('-' + key + ' ') in l or 'uploads' in l or 'starts' in l or 'updated' in l: print(re.sub(r'"clock":\[[0-9,]*\],|"kind":"game",|"of":null,', '', l)[:560])
