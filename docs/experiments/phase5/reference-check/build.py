# Puts the data reference together: text, table definitions, examples and test values, all from files that were run.
import json, sys, hashlib
P = sys.argv[1]; E = json.load(open(sys.argv[2])); g, V = E['game'], E['values']; j = lambda x: json.dumps(x, ensure_ascii=False)
H = lambda s: hashlib.sha256(s.encode()).hexdigest()
def show(rec, inner=()):
    out = []
    for k, v in rec.items():
        if k in inner: out.append(f'  {j(k)}: {{\n' + ',\n'.join(f'    {j(a)}: {j(b)}' for a, b in v.items()) + '\n  }')
        else: out.append(f'  {j(k)}: {j(v)}')
    return '{\n' + ',\n'.join(out) + '\n}'
part = ' '.join(g['log'].split()[:3]); num = H(g['id'] + ' ' + part)[:16]
assert E['loss'] == [0, 0, 5.2, 0.1, 0, 51.6, 0]
s = f'''
## 19. Examples and test values

A program made these examples with the rules above, Stockfish 19 and Maia-3. Line breaks are only for reading.

**A game against the computer, with its review.** White gives up the queen, takes that back and mates. The sixth half-move of the current line, `g8f6`, allows mate in one: it loses 51.6 points and is the only key moment. `d1h5` loses 5.2, an inaccuracy. The two notes are a variation you added: `g7g6` and `h5f3` instead.

```json
{show(g, ('notes', 'review'))}
```

**A day,** with the chosen puzzle rating, a missed puzzle and your Chess.com rating:

```json
{show(E['day'], ('e',))}
```

**The settings,** after a few changes:

```json
{show(E['settings'], ('e',))}
```

**The same game, deleted and emptied:**

```json
{j(E['gone'])}
```

| Test | Input | Result |
|---|---|---|
| JSON text | An object with the keys `b` (1, null and `1/2-1/2` in a list) and `a` (é, a space, x in double quotes, a line feed) | `{V['fingerprint'][1]}` |
| Fingerprint | That text | `{V['fingerprint'][2]}` |
| `review.moves` | The example's log | `{V['moves']}` |
| `seen` | The example game | `{V['seen']}` |
| Place | After `e2e4 e7e5` | `{V['place of 1.e4 e5']}` |
| Number for the computer's reply | The example's ID, and its log up to `d1h5` | `{num}`, which is {int(num, 16) / 2 ** 64:.6f} |
| Second version's ID | iCloud has the example game, but with `g7g6` in place of `g8f6` | `{V['second version']}` |
| ID of an import | `lichess.org/AbCd1234` | `{V['web lichess']}` |
| ID of an import | `chess.com/live/1234567890` | `{V['web chess.com']}` |
| ID of an import | No address and no FEN, `e2e4 e7e5`, Anna, Ben, 2026.11.01, 18:22:05, `*` | `{V['file without address']}` |
| Accuracy | The example game, ignoring that it's too short | White {V['accuracy'][0]}, Black {V['accuracy'][1]:.1f} |
| Pairing, step 1 | iPhone's key: `04` and 64 bytes `11`. Mac's key: `04` and 64 bytes `22`. iPhone's number: 32 bytes `33`. | `{V['commit']}` |
| Pairing, the code | The same, and the Mac's number: 32 bytes `44` | {V['code']} |
'''
t = ''.join(open(f'{P}/ref{i}.md').read() for i in (1, 2, 3)).replace('@@SCHEMA@@', open(f'{P}/schema.sql').read().strip()) + s
open(sys.argv[3], 'w').write(t); print(len(t), 'characters', t.count('\n'), 'lines')
