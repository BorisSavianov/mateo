import sys, re
src = open('sim.py').read()
src = src.replace("bad.append('needless copy')", "(bad.append('needless copy'), print('   needless copy in', L, live))").replace("bad.append('deleted again'); break", "bad.append('deleted again'); print('   deleted again', gid, was, at); break")
ns = {'__name__': 'x'}; exec(compile(src, 'x', 'exec'), ns)
for s in sys.argv[2:]: ns['history']((int(s), None, 60, int(sys.argv[1])))
