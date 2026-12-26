# The merge rules, as they would go into the app. No "last shared version" is needed: every rule looks only at the two versions in front of it.
import hashlib, json, copy
def text(x): return json.dumps(x, sort_keys=True, separators=(',', ':'), ensure_ascii=False)      # the one way a value is written before it's hashed
def dig(x): return hashlib.sha256(text(x).encode()).hexdigest()[:16]
def second_id(i, log): return hashlib.sha256((i + ' ' + ' '.join(log)).encode()).hexdigest()[:32]
def prefix(a, b): return len(a) <= len(b) and b[:len(a)] == a
def seen(g): return dig({k: v for k, v in g.items() if k not in ('kind', 'id', 'of', 'v', 'needs', 'clock', 'played', 'review', 'del')})      # what a deletion remembers of the game: every part a person can change, known to this version or not
def latest(a, b):                                                                # rule 1: a table of entries, each with its own stamp; the later change of each entry stays
    out = dict(a)
    for k, v in b.items():
        if k not in out or (tuple(v[1]), str(v[0])) > (tuple(out[k][1]), str(out[k][0])): out[k] = v
    return out
def rank(r): return (r['engine'], r['size'], r['done'], dig(r))
def review(a, b, log):                                                           # rule 2: a review belongs to one exact list of moves; of two that fit, the better one stays
    fit = [r for r in (a.get('review'), b.get('review')) if r and r['moves'] == dig(log)]; return copy.deepcopy(max(fit, key=rank)) if fit else None
def deletion(a, b, g, F):                                                        # rule 3: a deletion counts only if the device that deleted had seen everything now in the game
    A, B = a['del'], b['del']
    if A['on'] and B['on']: return dict(max(A, B, key=lambda d: tuple(d['at'])), seen=seen(g))
    if not A['on'] and not B['on']: return max(A, B, key=lambda d: tuple(d['at']))
    on, off = (A, B) if A['on'] else (B, A)
    if tuple(on['at']) < tuple(off['at']): return off                            # brought back later on purpose
    if on['seen'] == seen(g) or F == 'deletion always wins': return on
    return off if F != 'undone deletion keeps its time' else dict(off, at=on['at'])
def join(mine, theirs, F=None, rnd=None):
    """Rule 4: two versions of one game. Gives the game and, if they were played on differently, a second one."""
    if F == 'last writer wins': return copy.deepcopy(max(mine, theirs, key=lambda g: (tuple(g.get('played', [0, ''])), dig(g)))), None
    if 'gone' in mine or 'gone' in theirs:                                       # emptied thirty days after a deletion
        if 'gone' in mine and 'gone' in theirs: return copy.deepcopy(max(mine, theirs, key=lambda g: tuple(g['del']['at']))), None
        live, dead = (theirs, mine) if 'gone' in mine else (mine, theirs)
        if F == 'emptying is refused by iCloud': fits = not live['del']['on'] and tuple(live['del']['at']) < tuple(dead['del']['at'])
        else: fits = tuple(live['del']['at']) <= tuple(dead['del']['at'])
        return copy.deepcopy(dead if fits and seen(live) == dead['del']['seen'] else live), None
    a, b = mine['log'], theirs['log']; g = copy.deepcopy(theirs)
    if not prefix(a, b) and not prefix(b, a):
        n = next(i for i, (x, y) in enumerate(zip(a, b)) if x != y) + 1; k = copy.deepcopy(mine); k['of'] = mine['of'] or mine['id']
        k['id'] = {'random copy number': lambda: '%012x' % rnd.getrandbits(48), 'copy named after all its moves': lambda: second_id(mine['id'], a)}.get(F, lambda: second_id(mine['id'], a[:n]))()
        return g, k                                                              # iCloud's version stays exactly as it is
    for k in mine: g.setdefault(k, copy.deepcopy(mine[k]))                       # anything only one side knows is kept
    g['v'] = max(mine['v'], theirs['v'])
    play = theirs if len(b) > len(a) else mine if len(a) > len(b) else max(mine, theirs, key=lambda x: (tuple(x['played']), dig(x['clock'])))
    for f in ('log', 'clock', 'played'): g[f] = copy.deepcopy(play[f])
    g['aids'] = sorted({*mine['aids'], *theirs['aids']}) if F != 'hints from the longer game only' else list(play['aids'])
    r = review(mine, theirs, g['log']) if F != 'the latest review stays' else copy.deepcopy(mine.get('review') or theirs.get('review')); g.pop('review', None)
    if r: g['review'] = r
    g['notes'] = latest(mine['notes'], theirs['notes']) if F != 'removed lines leave no trace' else {**mine['notes'], **theirs['notes']}
    if 'extra' in mine and 'extra' in theirs: g['extra'] = theirs['extra'] if F == 'old' else latest(mine['extra'], theirs['extra'])
    g['del'] = deletion(mine, theirs, g, F); return g, None
def merge(mine, theirs, F=None, rnd=None):
    k = theirs['kind']
    if k == 'game': return join(mine, theirs, F, rnd)
    if F == 'other keys of a table record dropped': return dict(theirs, e=latest(mine['e'], theirs['e'])), None
    return {**mine, **theirs, 'v': max(mine['v'], theirs['v']), 'e': latest(mine['e'], theirs['e'])}, None      # settings and days of practice are both tables of entries
