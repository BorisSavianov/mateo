# Checks the documents: table columns, links to files and headings, and that every D, A, Q and R number exists in the log.
import re, sys, os, glob
W, root = sys.argv[1], sys.argv[2]; bad = 0
def slug(h): h = re.sub(r'[`*]', '', h.strip().lower()); h = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', h); return re.sub(r'\s', '-', re.sub(r'[^\w\s-]', '', h))
docs = {os.path.basename(p): open(p).read() for p in glob.glob(W + '/*.md')}; heads = {n: [slug(l.lstrip('#')) for l in re.sub(r'```.*?```', '', s, flags=re.S).split('\n') if l.startswith('#')] for n, s in docs.items()}
log = docs['chess-decision-log.md']; ids = set(re.findall(r'^### ([DR]-\d+)', log, re.M)) | set(re.findall(r'^\| ([AQ]-\d+)', log, re.M)) | set(re.findall(r'\b([QR]-\d+)\b', log))
for n, s in docs.items():
    plain = re.sub(r'```.*?```', lambda m: '\n' * m.group(0).count('\n'), s, flags=re.S); cols = None
    for i, l in enumerate(plain.split('\n'), 1):
        if l.startswith('|'):
            c = len(re.findall(r'(?<!\\)\|', re.sub(r'`[^`]*`', '', l)))
            if cols and c != cols: print(n, i, 'columns', c, 'instead of', cols, l[:80]); bad += 1
            cols = cols or c
        else: cols = None
        for t in re.findall(r'\]\(([^)]+)\)', l):
            if t.startswith('http'): continue
            f, _, a = t.partition('#'); f = f or n; p = os.path.normpath(os.path.join(root, f))
            if f.endswith('.md') and os.path.basename(f) in docs:
                if a and a not in heads[os.path.basename(f)]: print(n, i, 'no heading', t); bad += 1
            elif not os.path.exists(p): print(n, i, 'no file', t); bad += 1
        for x in re.findall(r'\b([DAQR]-\d{3})\b', l):
            if x not in ids: print(n, i, 'unknown number', x); bad += 1
        if re.search(r'[—]|\s–\s', l): print(n, i, 'dash', l[:90])
print(bad, 'problems in', len(docs), 'documents')
