# Speed of a plain Stockfish process over time. usage: sustain.py <engine> <network> <seconds>
import subprocess, sys, time, re
p=subprocess.Popen([sys.argv[1]],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,bufsize=1)
def w(s): p.stdin.write(s+'\n'); p.stdin.flush()
def until(word):
    n=0
    while True:
        l=p.stdout.readline()
        if not l: sys.exit('the engine ended: '+str(p.poll()))
        m=re.search(r' nps (\d+)',l); n=int(m.group(1)) if m else n
        if l.startswith(word): return n
w('setoption name EvalFile value '+sys.argv[2]); w('setoption name Threads value 4'); w('setoption name Hash value 64'); w('isready'); until('readyok'); t0=time.time(); out=[]
while time.time()-t0<float(sys.argv[3]):
    w('ucinewgame'); w('position fen r1bq1rk1/pp2bppp/2n1pn2/3p4/2PP4/2N2N2/PP2BPPP/R1BQ1RK1 w - - 0 9'); w('go movetime 4800'); n=until('bestmove'); out.append(f'{time.time()-t0:.0f}s:{n/1e6:.2f}')
print(' '.join(out)); w('quit'); p.wait(5)
