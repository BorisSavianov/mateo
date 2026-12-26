import sys; sys.path.insert(0, sys.argv[1]); import syncsim as S, json
def sh(b): return json.dumps({k: v for k, v in b.items() if k not in ('stamp', 'clock', 'kind')}, separators=(',', ':'))[:230]
for name in ('put', 'receive', 'wipe', 'fetch', 'send', 'new_generation'):
    def wrap(name=name, f=getattr(S.Device, name)):
        def g(self, *a):
            if name == 'put': r = f(self, *a); print(f'{self.n} saves {a[0]["kind"]} {sh(a[0])}'); return r
            if name == 'receive':
                r0 = self.rows.get(a[0]); pre = 'unsent change' if r0 and r0['dirty'] else 'clean' if r0 else 'new'; r = f(self, *a); r1 = self.rows[a[0]]; print(f'{self.n}   gets {a[0]} v{a[1]} ({pre}) {sh(a[2])}\n        -> dirty={r1["dirty"]} {sh(r1["body"])}'); return r
            if name in ('fetch', 'send'): print(f'{self.n} {name}' + (' (interrupted)' if a[-1 if name == "fetch" else 1] else '')); return f(self, *a)
            if name == 'wipe': print(f'{self.n} starts empty')
            if name == 'new_generation' and self.gen != self.c.gen: print(f'{self.n} iCloud was emptied, uploads again')
            return f(self, *a)
        return g
    setattr(S.Device, name, wrap())
sv = S.Cloud.save
def save(self, n, tag, body): r = sv(self, n, tag, body); print(f'    cloud: {n} tag {tag} -> {r[0]} v{r[1][0]}'); return r
S.Cloud.save = save
print(S.history((int(sys.argv[2]), None, int(sys.argv[3]), int(sys.argv[4]))))
