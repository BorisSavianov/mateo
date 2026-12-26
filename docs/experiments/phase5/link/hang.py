import sys, time; sys.path.insert(0, sys.argv[1]); import link
t = time.time(); slow = []
for s in range(200000, 210000):
    a = time.time(); o = link.play((s, sys.argv[2], 6)); d = time.time() - a
    if d > .1: slow.append((s, round(d, 2), o[1], o[2]))
    if time.time() - t > 25 or len(slow) > 3: break
print(s, slow)
