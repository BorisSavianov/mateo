# Apply the reasons' rules (mate, material at the last quiet point, pattern) to the best and second-best line of confirmed good moves
import json, sys, math, chess, collections, random, os
P=sys.argv[2]; sys.path[:0]=[P, os.path.dirname(P)+'/x']
from cands import see
VAL={1:1,2:3,3:3,4:5,5:9,6:0}
wc=lambda e:(100.0 if e[1]>0 else 0.0) if e[0]=='mate' else 50+50*(2/(1+math.exp(-0.00368208*max(-1000,min(1000,e[1]))))-1)
mat=lambda b,c:sum(VAL[p.piece_type]*(1 if p.color==c else -1) for p in b.piece_map().values())
def quiet(b): return not b.is_check() and max([see(b,q) for q in {m.to_square for m in b.legal_moves if b.is_capture(m)}],default=0)<=0
def settle(fen,line,c,top=10):
    b=chess.Board(fen); base=mat(b,c); out=None; h=[0]
    for i,u in enumerate(line[:top]):
        m=chess.Move.from_uci(u)
        if m not in b.legal_moves: break
        b.push(m); h.append(mat(b,c)-base)
        if b.is_checkmate(): return h[-1]
        if i>=1 and quiet(b): out=h[-1]
    return out                                    # None: never quiet, so nothing is proven
src=open(P+'/motifs2.py').read().split("if __name__")[0].replace("R = json.load(open(sys.argv[1])); G = json.load(open(sys.argv[2]))",""); src=src.replace("sys.path.insert(0, sys.argv[3]); ","")
ns={}; exec(src,ns); pattern=ns['pattern']
C=collections.defaultdict(collections.Counter); ex=collections.defaultdict(list); tot=collections.Counter()
for r in json.load(open(sys.argv[1])):
    L=r['l']; i=next((k for k,e in enumerate(L) if e[2][0]==r['u']),None)
    if i is None: C[r['k']]['(label not confirmed)']+=1; continue
    me=L[i]; rest=max((e for k,e in enumerate(L) if k!=i),key=wc,default=None); gap=wc(me)-wc(rest)
    ok=(wc(L[0])-wc(me)<2 and wc(me)>=50 and wc(rest)<90 and gap>=5) if r['k']=='Brilliant' else (i==0 and gap>=10 and wc(me)>10 and wc(rest)<90)
    if not ok: C[r['k']]['(label not confirmed)']+=1; continue
    tot[r['k']]+=1; c=chess.Board(r['f']).turn; a=settle(r['f'],me[2],c); b=settle(r['f'],rest[2],c); p=None
    if me[0]=='mate' and me[1]>0: k='mates' if me[1]<=6 else 'mate too long'
    elif rest[0]=='mate' and rest[1]<0: k='stops mate' if -rest[1]<=6 else 'mate against too long'
    elif a is not None and b is not None and a-b>=1:
        if a>=1: p=pattern(r['f'],me[2],c); k='wins material'
        else: k='avoids losing material'
    else: k='nothing proven'
    C[r['k']][k]+=1; ex[k].append((r,a,b,p,me,rest))
    if p and p[0] not in ('exchanges','longer line'): C[r['k']]['   of these with a named pattern']+=1
for k in C: print(k,tot[k],'confirmed'); [print(f'   {v:3d}  {100*v/max(1,tot[k]):.0f}%  {n}') for n,v in C[k].most_common()]
random.seed(5)
for k in ('wins material','avoids losing material','stops mate','nothing proven'):
    print('\n'+k)
    for r,a,b,p,me,rest in random.sample(ex[k],min(5,len(ex[k]))):
        B=chess.Board(r['f']); s=lambda l:B.variation_san([chess.Move.from_uci(u) for u in l[:8]]); print(f"  {r['k'][:1]} {B.san(chess.Move.from_uci(r['u']))} {p[0] if p else ''} | {s(me[2])} ({a}, {wc(me):.0f}) | else {s(rest[2])} ({b}, {wc(rest):.0f})")
