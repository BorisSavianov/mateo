# Give Stockfish positions a person could set up by hand and see whether the process survives
import subprocess, sys
P = {'normal': 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', 'no kings': '8/8/8/3q4/8/8/3Q4/8 w - - 0 1', 'no black king': '8/8/8/8/8/8/3Q4/4K3 w - - 0 1', 'two white kings': '4k3/8/8/8/8/8/8/K3K3 w - - 0 1',
 'side not to move in check': '4k3/8/8/8/8/8/4R3/4K3 w - - 0 1', 'pawn on last rank': 'P3k3/8/8/8/8/8/8/4K3 w - - 0 1', 'kings touching': '8/8/8/3kK3/8/8/8/8 w - - 0 1', 'empty board': '8/8/8/8/8/8/8/8 w - - 0 1',
 '60 queens': 'QQQQQQQk/QQQQQQQQ/QQQQQQQQ/QQQQQQQQ/QQQQQQQQ/QQQQQQQQ/QQQQQQQQ/KQQQ4 w - - 0 1', '9 queens and all pieces': 'QQQQQQQk/QQ6/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 1', 'most legal moves (218)': 'R6R/3Q4/1Q4Q1/4Q3/2Q4Q/Q4Q2/pp1Q4/kBNN1KB1 w - - 0 1',
 'castling without rook': '4k3/8/8/8/8/8/8/4K3 w KQ - 0 1', 'impossible en passant': '4k3/8/8/8/8/8/8/4K3 w - e6 0 1', 'triple check': '4k3/8/3N1N2/8/8/8/4R3/4K3 b - - 0 1', 'already mated': 'R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1', 'stalemate': '7k/5Q2/6K1/8/8/8/8/8 b - - 0 1', 'garbage': 'hello world', 'too few ranks': '8/8/8 w - - 0 1'}
for n, f in P.items():
    try:
        r = subprocess.run([sys.argv[1]], input=f'setoption name EvalFile value {sys.argv[2]}\nucinewgame\nposition fen {f}\ngo nodes 20000\n', capture_output=True, text=True, timeout=12, cwd=sys.argv[3])
        last = [l for l in (r.stdout + r.stderr).strip().splitlines() if l][-1:] or ['']
        print(f'{n:28} exit {r.returncode:4}  {last[0][:110]}')
    except subprocess.TimeoutExpired: print(f'{n:28} still running after 12 s')
