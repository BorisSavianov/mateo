import subprocess,sys,time,statistics as st,json,glob
T=sys.argv[1]; net=glob.glob(T+'/sf-net/*.nnue')[0]
games=json.load(open('docs/experiments/phase5/results/lines.json'))
p=subprocess.Popen([T+'/review/stockfish'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,bufsize=1)
def w(s): p.stdin.write(s+'\n'); p.stdin.flush()
def until(k):
    L=[]
    while True:
        l=p.stdout.readline()
        if not l: sys.exit('engine ended')
        L.append(l)
        if l.startswith(k): return L
w('uci'); until('uciok'); w('setoption name EvalFile value '+net); w('setoption name Threads value 1'); w('setoption name Hash value 16'); w('setoption name MultiPV value 3'); w('isready'); until('readyok')
import random; random.seed(8)
fens=[l.strip() for l in open('docs/experiments/maia-answers/fens.txt') if l.strip()]
fens=[f.split('|')[0].split('\t')[0] for f in random.sample(fens,30)]
print('example',fens[0])
t=[];first=[]
for f in fens:
    w('ucinewgame'); w('position fen '+f); w('isready'); until('readyok'); a=time.time(); w('go nodes 1000000'); fl=None
    while True:
        l=p.stdout.readline()
        if fl is None and ' multipv 3 ' in l: fl=time.time()-a
        if l.startswith('bestmove'): break
    t.append(time.time()-a); first.append(fl or 0)
w('quit')
s=sorted(t); print('n',len(t),'median %.2f  95%% %.2f  max %.2f s; first three lines after %.3f s (median)'%(st.median(t),s[int(.95*len(s))-1],s[-1],st.median(first)))
