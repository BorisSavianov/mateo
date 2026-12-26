// Written by Scripts/make-reason-reference.py from docs/experiments. Do not edit.
// One slip a line: game, half-move from 0, label and the test program's verdict.

let referenceSlips = """
0 20 blunder loses: left unprotected
0 21 blunder misses: left unprotected
0 24 blunder loses: left unprotected
0 29 inaccuracy -
0 30 mistake -
0 31 mistake -
0 32 blunder -
0 33 mistake -
0 34 mistake -
0 36 mistake loses: longer line
0 39 inaccuracy loses: left unprotected
0 42 inaccuracy -
0 43 inaccuracy -
0 47 inaccuracy loses: two threats at once
0 49 blunder material, not named
0 50 blunder loses: longer line
0 51 mistake misses: longer line
0 59 inaccuracy -
0 60 mistake loses: left unprotected
1 5 mistake -
1 7 mistake loses: two threats at once
1 8 blunder misses: two threats at once
1 11 inaccuracy loses: longer line
1 12 mistake misses: longer line
1 13 mistake -
1 14 mistake -
1 18 mistake -
1 20 blunder loses: exchanges
1 21 blunder misses: exchanges
1 24 blunder material, not named
1 25 mistake material, not named
1 27 mistake -
1 28 blunder -
1 29 inaccuracy -
1 30 mistake loses: longer line
1 31 inaccuracy misses: longer line
1 32 inaccuracy loses: longer line
1 33 inaccuracy misses: longer line
1 34 inaccuracy loses: trapped piece
2 2 inaccuracy misses: longer line
2 10 mistake material, not named
2 11 inaccuracy -
2 18 inaccuracy -
2 19 mistake -
2 20 mistake -
2 21 mistake -
2 22 mistake -
2 27 mistake -
2 29 inaccuracy -
2 35 inaccuracy -
2 36 mistake -
2 40 mistake -
2 42 blunder -
2 43 inaccuracy -
2 45 inaccuracy -
2 47 blunder -
2 49 blunder -
2 53 mistake loses: longer line
2 58 blunder loses: exchanges
2 60 inaccuracy -
2 62 inaccuracy -
2 63 inaccuracy -
2 64 mistake -
2 65 blunder loses: longer line
2 66 blunder misses: longer line
2 68 blunder -
2 69 blunder -
2 71 blunder -
2 72 blunder loses: left unprotected
3 3 mistake -
3 4 inaccuracy -
3 11 inaccuracy -
3 13 inaccuracy -
3 16 inaccuracy material, not named
3 21 inaccuracy -
3 23 inaccuracy -
3 30 inaccuracy -
3 32 inaccuracy -
3 37 inaccuracy loses: left unprotected
3 38 mistake misses: left unprotected
3 42 blunder loses: left unprotected
4 12 inaccuracy -
4 16 blunder loses: longer line
4 18 blunder loses: taken by a cheaper piece
4 19 blunder misses: taken by a cheaper piece
4 21 mistake -
4 22 inaccuracy -
4 23 inaccuracy -
4 27 inaccuracy material, not named
4 28 mistake -
4 31 inaccuracy loses: longer line
4 32 inaccuracy misses: longer line
4 33 inaccuracy -
4 35 blunder loses: longer line
4 37 mistake -
4 40 blunder misses: left unprotected
4 42 mistake loses: longer line
5 22 inaccuracy -
5 24 inaccuracy -
5 26 mistake -
5 30 mistake -
5 31 blunder -
5 32 mistake loses: longer line
5 33 blunder misses: longer line
5 35 inaccuracy -
5 36 blunder -
5 37 inaccuracy -
5 38 mistake misses: longer line
5 42 inaccuracy allows mate in
6 6 inaccuracy material, not named
6 13 inaccuracy -
6 14 inaccuracy -
6 18 mistake -
6 20 mistake -
6 23 blunder misses: exchanges
6 33 mistake loses: longer line
6 34 mistake misses: longer line
6 35 inaccuracy loses: left unprotected
7 20 inaccuracy -
7 22 mistake loses: longer line
7 24 mistake loses: longer line
7 25 mistake misses: longer line
7 31 blunder loses: left unprotected
7 48 blunder allows mate in
7 49 blunder misses mate in
8 5 mistake loses: longer line
8 6 mistake misses: longer line
8 7 inaccuracy material, not named
8 8 inaccuracy material, not named
8 10 inaccuracy material, not named
8 11 inaccuracy material, not named
8 12 inaccuracy -
8 13 inaccuracy material, not named
8 20 mistake -
8 24 blunder loses: longer line
8 25 mistake -
8 26 mistake loses: left unprotected
9 7 inaccuracy -
9 8 mistake -
9 21 inaccuracy -
9 31 blunder loses: two threats at once
9 51 inaccuracy -
9 53 inaccuracy allows mate in
9 54 mistake misses mate in
9 62 blunder loses: left unprotected
10 12 mistake material, not named
10 15 mistake misses: longer line
10 22 mistake loses: attacked more often than protected
10 27 mistake -
10 29 blunder loses: left unprotected
10 35 inaccuracy loses: left unprotected
10 58 inaccuracy material, not named
10 59 inaccuracy material, not named
10 60 inaccuracy -
10 62 inaccuracy loses: longer line
10 67 inaccuracy misses: longer line
11 22 inaccuracy -
11 26 blunder loses: longer line
11 27 blunder misses: longer line
11 28 mistake -
11 31 inaccuracy -
11 32 blunder loses: longer line
11 38 inaccuracy loses: longer line
12 1 inaccuracy -
12 8 mistake loses: protector removed
12 18 inaccuracy -
12 38 inaccuracy loses: longer line
12 40 mistake -
12 46 inaccuracy loses: longer line
12 53 mistake material, not named
12 54 inaccuracy material, not named
12 59 inaccuracy -
12 62 mistake loses: left unprotected
13 13 inaccuracy -
13 25 inaccuracy -
13 27 mistake loses: longer line
13 28 inaccuracy -
13 30 mistake -
13 32 blunder loses: left unprotected
13 35 mistake loses: longer line
13 36 mistake misses: longer line
13 47 inaccuracy misses: longer line
13 49 blunder -
13 52 blunder -
13 53 mistake -
13 54 inaccuracy -
13 61 mistake loses: longer line
13 64 mistake loses: pin
13 74 inaccuracy misses: longer line
13 77 inaccuracy -
13 78 inaccuracy -
14 3 inaccuracy material, not named
14 9 mistake misses: longer line
14 10 inaccuracy material, not named
14 11 mistake -
14 14 inaccuracy misses: two threats at once
14 20 mistake -
14 21 mistake -
14 24 inaccuracy material, not named
14 26 mistake misses: longer line
14 28 blunder loses: longer line
14 29 blunder loses: left unprotected
14 44 inaccuracy loses: longer line
14 48 inaccuracy -
14 51 inaccuracy loses: longer line
14 72 blunder loses: longer line
14 73 blunder allows mate in
14 76 blunder loses: left unprotected
14 84 blunder loses: left unprotected
15 4 inaccuracy material, not named
15 6 inaccuracy misses: longer line
15 9 mistake -
15 17 inaccuracy -
15 20 inaccuracy -
15 31 inaccuracy -
15 35 inaccuracy -
15 37 mistake -
15 39 inaccuracy material, not named
15 40 blunder loses: longer line
16 18 mistake -
16 19 mistake misses: discovered attack
16 20 mistake loses: longer line
16 21 mistake misses: longer line
16 22 mistake loses: discovered attack
16 29 blunder loses: longer line
16 30 blunder misses: longer line
16 31 blunder loses: longer line
16 37 inaccuracy loses: fork
17 14 blunder loses: exchanges
17 15 mistake -
17 17 blunder loses: taken by a cheaper piece
17 41 inaccuracy loses: longer line
18 9 inaccuracy -
18 10 mistake -
18 16 inaccuracy misses: longer line
18 18 mistake -
18 21 mistake -
18 22 inaccuracy -
18 24 mistake -
18 25 mistake -
18 26 mistake -
18 27 blunder -
18 28 mistake -
18 31 inaccuracy -
18 33 blunder loses: left unprotected
19 15 blunder loses: attacked more often than protected
19 17 inaccuracy -
19 23 inaccuracy loses: longer line
19 62 inaccuracy loses: left unprotected
19 66 blunder -
19 67 mistake -
19 68 inaccuracy -
19 70 inaccuracy loses: pin
19 73 blunder loses: left unprotected
19 75 inaccuracy loses: longer line
19 76 blunder misses: longer line
19 77 blunder loses: left unprotected
20 25 inaccuracy -
20 26 inaccuracy -
20 28 mistake -
20 32 mistake -
20 35 blunder loses: left unprotected
20 116 blunder misses mate in
20 117 blunder misses: left unprotected
21 8 inaccuracy -
21 9 inaccuracy -
21 13 inaccuracy -
21 19 inaccuracy -
21 24 inaccuracy -
21 28 mistake loses: longer line
21 32 blunder loses: left unprotected
22 7 inaccuracy -
22 9 mistake -
22 12 mistake loses: longer line
22 14 blunder loses: left unprotected
22 16 inaccuracy -
22 17 mistake -
22 18 inaccuracy material, not named
22 28 inaccuracy loses: left unprotected
22 99 inaccuracy misses mate in
22 103 blunder misses: check wins time
22 107 mistake -
22 108 blunder -
22 109 blunder material, not named
22 115 blunder loses: promotion
22 116 mistake misses: promotion
22 119 blunder loses: promotion
22 122 blunder misses mate in
22 125 blunder allows mate in
23 8 inaccuracy loses: longer line
23 9 inaccuracy misses: longer line
23 12 mistake -
23 14 mistake material, not named
23 17 mistake -
23 20 mistake -
23 24 mistake -
23 28 mistake -
23 29 blunder -
23 38 mistake -
23 40 mistake loses: left unprotected
23 42 inaccuracy loses: exchanges
24 10 inaccuracy -
24 19 inaccuracy -
24 20 inaccuracy -
24 26 mistake misses: exchanges
24 27 mistake -
24 30 inaccuracy -
24 31 mistake -
24 34 blunder -
24 36 mistake misses: exchanges
24 37 mistake -
24 39 inaccuracy -
24 40 blunder misses: longer line
24 43 mistake loses: pin
24 45 blunder -
24 46 blunder material, not named
24 47 blunder allows mate in
24 50 blunder misses mate in
25 9 inaccuracy -
25 11 inaccuracy -
25 12 mistake -
25 13 mistake -
25 15 mistake -
25 18 mistake -
25 20 mistake -
25 21 mistake -
25 23 blunder loses: longer line
26 3 mistake -
26 4 mistake material, not named
26 5 inaccuracy -
26 6 mistake -
26 7 mistake -
26 12 mistake -
26 13 inaccuracy -
26 14 mistake -
26 15 inaccuracy -
26 17 inaccuracy -
26 19 inaccuracy -
26 21 mistake -
26 24 inaccuracy material, not named
26 26 inaccuracy -
26 27 mistake loses: longer line
26 29 inaccuracy -
26 38 inaccuracy -
26 40 blunder material, not named
26 44 blunder allows mate in
27 2 inaccuracy misses: longer line
27 8 inaccuracy -
27 10 blunder loses: attacked more often than protected
27 13 inaccuracy -
27 14 inaccuracy -
27 18 inaccuracy loses: exchanges
27 41 inaccuracy loses: skewer
27 48 inaccuracy loses: two threats at once
27 49 blunder misses: two threats at once
27 50 blunder loses: longer line
27 51 mistake misses: longer line
27 52 mistake loses: attacked more often than protected
27 53 blunder misses: attacked more often than protected
27 54 mistake -
27 56 mistake loses: taken by a cheaper piece
28 14 mistake -
28 18 mistake -
28 25 inaccuracy -
28 26 inaccuracy -
28 30 inaccuracy material, not named
28 31 mistake -
28 32 mistake -
28 33 mistake material, not named
28 34 blunder loses: longer line
28 39 inaccuracy material, not named
28 41 blunder loses: attacked more often than protected
28 44 mistake loses: left unprotected
28 48 inaccuracy -
28 56 inaccuracy -
28 57 blunder loses: left unprotected
28 66 inaccuracy misses: longer line
28 68 mistake loses: longer line
28 70 inaccuracy -
28 77 inaccuracy misses: left unprotected
28 85 blunder loses: left unprotected
29 9 mistake -
29 10 blunder material, not named
29 13 inaccuracy misses: longer line
29 14 blunder loses: longer line
29 38 inaccuracy loses: left unprotected
30 5 inaccuracy loses: attacked more often than protected
30 7 inaccuracy -
30 8 inaccuracy -
30 9 inaccuracy -
30 10 inaccuracy -
30 12 mistake -
30 14 mistake -
30 19 inaccuracy -
30 22 inaccuracy -
30 23 mistake material, not named
30 24 mistake loses: attacked more often than protected
30 26 blunder -
30 27 blunder loses: left unprotected
30 62 blunder loses: fork
31 2 inaccuracy misses: longer line
31 10 inaccuracy -
31 12 mistake -
31 14 inaccuracy -
31 23 blunder misses: longer line
31 24 blunder loses: attacked more often than protected
32 1 inaccuracy -
32 13 mistake -
32 14 inaccuracy -
32 15 mistake -
32 18 blunder -
32 20 inaccuracy misses: longer line
32 24 inaccuracy -
32 32 inaccuracy -
32 33 inaccuracy misses: longer line
32 35 blunder material, not named
32 41 mistake loses: left unprotected
33 9 mistake loses: check wins time
33 14 inaccuracy misses: longer line
33 17 inaccuracy -
33 25 mistake -
33 26 inaccuracy -
33 27 blunder -
33 28 blunder -
33 30 mistake loses: two threats at once
33 31 mistake misses: two threats at once
33 33 mistake -
33 34 blunder loses: left unprotected
33 37 blunder -
33 38 blunder -
33 39 blunder allows mate in
33 40 blunder misses mate in
33 41 mistake -
33 42 mistake -
33 43 blunder allows mate in
34 3 mistake -
34 4 blunder loses: left unprotected
34 11 mistake -
34 17 blunder -
34 18 blunder -
34 19 mistake -
34 20 inaccuracy -
34 21 inaccuracy -
34 23 blunder -
34 24 mistake -
34 25 blunder loses: left unprotected
34 36 inaccuracy misses mate in
34 37 inaccuracy allows mate in
34 46 blunder misses mate in
34 50 blunder misses: longer line
34 53 blunder -
34 56 mistake -
34 60 mistake -
34 66 inaccuracy -
34 72 inaccuracy loses: longer line
34 75 inaccuracy loses: left unprotected
34 95 blunder loses: left unprotected
34 106 blunder loses: longer line
34 107 blunder loses: longer line
35 11 blunder -
35 13 mistake loses: pin
35 14 mistake -
35 15 blunder loses: attacked more often than protected
35 20 mistake -
35 21 mistake loses: left unprotected
36 7 inaccuracy -
36 8 mistake -
36 10 inaccuracy loses: longer line
36 14 inaccuracy loses: longer line
36 28 mistake loses: longer line
36 29 mistake -
36 37 mistake loses: longer line
36 47 inaccuracy -
36 48 blunder allows mate in
36 49 blunder misses mate in
36 52 blunder loses: longer line
36 56 inaccuracy loses: taken by a cheaper piece
37 2 inaccuracy -
37 13 inaccuracy -
37 16 mistake loses: longer line
37 17 blunder loses: left unprotected
37 18 blunder misses: left unprotected
37 19 mistake -
37 20 mistake -
37 23 mistake -
37 24 inaccuracy -
37 25 inaccuracy loses: longer line
37 26 blunder loses: left unprotected
37 29 inaccuracy -
37 31 mistake -
37 32 blunder -
37 33 inaccuracy -
37 34 inaccuracy -
37 36 mistake loses: longer line
37 37 inaccuracy misses: longer line
37 38 mistake loses: longer line
37 67 inaccuracy loses: left unprotected
37 69 blunder loses: check wins time
37 76 inaccuracy -
37 77 blunder loses: longer line
37 78 blunder misses: longer line
37 81 mistake misses: longer line
37 82 blunder -
37 83 blunder material, not named
37 84 blunder loses: promotion
37 86 inaccuracy allows mate in
38 13 blunder -
38 14 blunder -
38 15 blunder -
38 16 blunder -
38 22 inaccuracy material, not named
38 23 mistake loses: exchanges
38 24 blunder misses: exchanges
38 26 mistake -
38 29 inaccuracy loses: longer line
38 33 mistake -
38 35 inaccuracy -
38 38 blunder -
38 47 inaccuracy misses: longer line
38 48 blunder loses: left unprotected
38 57 inaccuracy loses: fork
38 58 inaccuracy allows mate in
38 59 mistake misses mate in
38 63 mistake -
38 66 blunder material, not named
38 68 inaccuracy loses: longer line
38 69 mistake misses: longer line
38 70 mistake loses: longer line
38 73 blunder loses: left unprotected
39 6 inaccuracy -
39 16 inaccuracy -
39 17 inaccuracy -
39 19 mistake loses: longer line
39 20 mistake misses: longer line
39 21 mistake misses: two threats at once
39 23 inaccuracy -
39 24 mistake -
39 28 inaccuracy -
39 29 inaccuracy -
39 30 mistake loses: left unprotected
39 45 inaccuracy -
39 46 inaccuracy -
39 47 inaccuracy -
39 49 blunder -
39 50 blunder -
39 52 blunder loses: attacked more often than protected
39 53 blunder loses: longer line
39 54 blunder misses: longer line
39 55 mistake material, not named
39 71 blunder loses: left unprotected
40 3 mistake -
40 4 inaccuracy -
40 9 mistake loses: longer line
40 10 blunder misses: longer line
40 15 inaccuracy -
40 18 inaccuracy -
40 19 blunder loses: left unprotected
40 23 inaccuracy -
40 36 mistake -
40 41 mistake misses: longer line
40 42 blunder -
40 44 mistake loses: longer line
40 45 mistake misses: longer line
40 51 blunder loses: pin
40 52 mistake misses: pin
40 53 mistake -
40 54 blunder loses: check wins time
40 56 blunder allows mate in
41 17 inaccuracy loses: longer line
41 18 inaccuracy misses: longer line
41 21 blunder loses: longer line
41 22 inaccuracy misses: longer line
41 24 inaccuracy loses: longer line
41 26 inaccuracy loses: longer line
41 27 mistake loses: attacked more often than protected
41 30 inaccuracy material, not named
41 33 mistake -
41 37 inaccuracy loses: longer line
42 10 inaccuracy -
42 13 mistake loses: two threats at once
42 14 mistake misses: two threats at once
42 26 inaccuracy -
42 27 mistake -
42 28 mistake -
42 29 inaccuracy -
42 30 inaccuracy misses: longer line
42 32 mistake misses: longer line
42 40 inaccuracy -
42 41 inaccuracy -
42 42 inaccuracy -
42 48 inaccuracy -
42 49 inaccuracy -
42 51 blunder loses: longer line
42 55 blunder loses: left unprotected
42 56 inaccuracy misses: left unprotected
43 3 inaccuracy misses: exchanges
43 8 inaccuracy -
43 18 inaccuracy -
43 19 mistake -
43 20 inaccuracy loses: longer line
43 21 inaccuracy misses: longer line
43 24 blunder loses: taken by a cheaper piece
44 2 blunder loses: left unprotected
44 5 inaccuracy loses: longer line
44 6 inaccuracy misses: longer line
44 13 mistake -
44 14 blunder loses: longer line
44 15 blunder misses: longer line
44 18 mistake misses: longer line
44 23 inaccuracy -
44 25 inaccuracy -
44 28 mistake loses: attacked more often than protected
44 29 mistake misses: attacked more often than protected
44 30 mistake misses: left unprotected
44 38 inaccuracy loses: longer line
44 46 inaccuracy loses: longer line
44 49 inaccuracy misses: longer line
44 50 inaccuracy loses: longer line
44 51 blunder misses: longer line
44 52 blunder loses: fork
44 53 blunder loses: left unprotected
44 54 blunder -
44 55 blunder allows mate in
44 56 mistake misses mate in
44 57 mistake allows mate in
44 58 mistake misses mate in
44 59 inaccuracy loses: left unprotected
44 60 blunder allows mate in
44 61 blunder misses mate in
45 8 inaccuracy -
45 13 inaccuracy -
45 15 blunder loses: taken by a cheaper piece
45 37 inaccuracy misses: left unprotected
45 40 inaccuracy -
45 41 inaccuracy -
45 57 inaccuracy allows mate in
46 15 inaccuracy misses: longer line
46 16 inaccuracy misses: longer line
46 17 inaccuracy material, not named
46 19 inaccuracy -
46 21 inaccuracy -
46 26 mistake -
46 27 mistake -
46 28 blunder loses: protector removed
46 33 blunder loses: longer line
47 2 inaccuracy -
47 8 inaccuracy -
47 10 mistake -
47 11 inaccuracy -
47 12 inaccuracy -
47 13 inaccuracy loses: longer line
47 14 blunder loses: two threats at once
47 15 inaccuracy loses: attacked more often than protected
47 16 mistake misses: attacked more often than protected
47 17 mistake -
47 21 blunder -
47 24 inaccuracy -
47 30 blunder loses: left unprotected
47 31 blunder misses: left unprotected
47 32 blunder loses: left unprotected
48 9 inaccuracy -
48 16 inaccuracy -
48 17 mistake -
48 19 blunder loses: left unprotected
48 36 inaccuracy loses: exchanges
48 40 inaccuracy loses: longer line
48 46 blunder loses: longer line
48 48 inaccuracy loses: left unprotected
48 50 mistake material, not named
48 51 mistake material, not named
48 52 blunder loses: two threats at once
48 55 blunder loses: left unprotected
49 2 inaccuracy loses: left unprotected
49 3 inaccuracy misses: left unprotected
49 5 inaccuracy misses: longer line
49 6 inaccuracy -
49 7 mistake misses: left unprotected
49 11 inaccuracy -
49 15 inaccuracy misses: longer line
49 18 mistake -
49 19 inaccuracy -
49 22 blunder misses: longer line
49 25 inaccuracy -
49 26 blunder material, not named
49 28 mistake -
49 29 blunder misses: longer line
49 30 blunder loses: left unprotected
49 55 inaccuracy loses: longer line
49 57 blunder allows mate in
49 58 blunder misses mate in
49 59 blunder allows mate in
49 60 blunder misses mate in
49 61 blunder allows mate in
49 62 blunder misses mate in
49 65 blunder allows mate in
50 1 inaccuracy -
50 2 inaccuracy -
50 3 mistake -
50 8 blunder loses: taken by a cheaper piece
51 17 inaccuracy -
51 20 inaccuracy -
51 40 inaccuracy material, not named
51 44 mistake loses: longer line
51 47 blunder -
51 48 blunder -
51 49 mistake -
51 50 mistake loses: left unprotected
51 52 mistake material, not named
52 4 inaccuracy material, not named
52 5 inaccuracy material, not named
52 22 inaccuracy -
52 26 inaccuracy -
52 27 inaccuracy -
52 32 inaccuracy -
52 37 inaccuracy -
52 43 blunder material, not named
53 12 inaccuracy loses: left unprotected
53 13 inaccuracy misses: left unprotected
53 15 mistake -
53 16 inaccuracy -
53 17 inaccuracy loses: taken by a cheaper piece
53 18 blunder misses: taken by a cheaper piece
54 20 mistake -
54 23 inaccuracy -
54 24 inaccuracy loses: skewer
54 26 blunder loses: longer line
54 33 blunder material, not named
54 34 mistake material, not named
54 36 mistake -
54 39 mistake loses: left unprotected
54 41 mistake loses: longer line
54 43 blunder loses: longer line
54 45 mistake loses: longer line
55 14 inaccuracy -
55 16 inaccuracy -
55 17 inaccuracy -
55 20 inaccuracy -
55 28 mistake -
55 29 mistake material, not named
55 32 mistake -
55 33 blunder -
55 34 blunder -
55 39 blunder -
55 43 blunder loses: left unprotected
55 45 mistake loses: attacked more often than protected
55 49 inaccuracy allows mate in
56 11 inaccuracy -
56 12 mistake -
56 15 inaccuracy -
56 19 blunder material, not named
56 21 inaccuracy misses: longer line
57 13 inaccuracy -
57 16 inaccuracy -
57 18 inaccuracy misses: longer line
57 23 inaccuracy misses: longer line
57 25 inaccuracy -
57 34 mistake -
57 44 inaccuracy -
57 47 inaccuracy -
57 48 mistake loses: two threats at once
57 49 inaccuracy misses: two threats at once
57 50 inaccuracy loses: two threats at once
57 51 mistake misses: two threats at once
57 52 mistake loses: longer line
57 59 blunder loses: left unprotected
57 61 blunder -
58 3 mistake -
58 4 mistake -
58 5 mistake loses: left unprotected
58 7 mistake loses: left unprotected
58 9 inaccuracy -
58 56 blunder -
58 57 blunder -
58 58 blunder -
58 61 blunder -
58 62 blunder -
58 73 blunder -
58 74 blunder -
58 77 blunder -
58 78 inaccuracy misses: left unprotected
58 85 mistake allows mate in
59 5 inaccuracy -
59 8 inaccuracy -
59 9 inaccuracy -
59 11 mistake -
59 16 mistake material, not named
59 17 mistake material, not named
59 21 inaccuracy -
59 22 inaccuracy -
59 25 mistake -
59 26 mistake -
59 27 mistake -
59 28 inaccuracy -
59 29 mistake loses: longer line
59 30 blunder loses: longer line
59 49 blunder loses: attacked more often than protected
59 50 blunder loses: taken by a cheaper piece
59 57 blunder loses: promotion
59 58 blunder misses: promotion
60 13 inaccuracy material, not named
60 17 inaccuracy -
60 18 blunder loses: longer line
60 19 blunder misses: longer line
60 20 inaccuracy -
60 21 blunder -
60 22 blunder loses: trapped piece
60 23 blunder misses: trapped piece
60 27 mistake loses: longer line
60 31 mistake -
60 32 mistake -
60 33 mistake -
60 36 mistake -
60 39 mistake -
60 41 mistake loses: longer line
60 45 inaccuracy allows mate in
61 6 inaccuracy loses: attacked more often than protected
61 7 inaccuracy loses: longer line
61 11 inaccuracy -
61 12 mistake -
61 15 blunder -
61 16 inaccuracy loses: longer line
61 19 blunder -
61 20 mistake -
61 21 mistake -
61 28 inaccuracy -
61 41 inaccuracy material, not named
62 4 inaccuracy -
62 8 mistake -
62 10 inaccuracy misses: longer line
62 11 mistake misses: left unprotected
62 12 mistake loses: left unprotected
62 13 inaccuracy misses: left unprotected
62 18 inaccuracy -
62 19 inaccuracy -
62 20 inaccuracy -
62 22 inaccuracy material, not named
62 24 blunder misses: left unprotected
62 60 inaccuracy loses: left unprotected
63 0 inaccuracy -
63 9 inaccuracy -
63 12 inaccuracy loses: longer line
63 13 inaccuracy -
63 18 inaccuracy material, not named
63 22 inaccuracy -
63 24 mistake loses: longer line
63 25 mistake -
63 26 mistake -
63 28 mistake -
63 36 inaccuracy -
63 37 mistake loses: longer line
63 38 mistake loses: longer line
63 39 mistake misses: longer line
63 40 inaccuracy loses: longer line
63 41 blunder misses: longer line
63 45 mistake -
63 53 blunder loses: fork
63 54 blunder misses: fork
63 55 blunder -
63 56 mistake -
63 57 mistake -
63 58 blunder -
63 63 blunder allows mate in
63 64 blunder misses mate in
63 71 blunder loses: promotion
63 77 blunder loses: pin
63 78 inaccuracy misses: pin
63 81 inaccuracy loses: left unprotected
64 6 inaccuracy -
64 21 inaccuracy loses: discovered attack
64 22 inaccuracy misses: discovered attack
64 24 inaccuracy -
64 30 mistake material, not named
64 32 inaccuracy -
64 36 blunder loses: longer line
65 2 inaccuracy -
65 6 inaccuracy -
65 7 mistake material, not named
65 8 mistake material, not named
65 9 inaccuracy loses: left unprotected
65 11 blunder -
65 12 blunder -
65 13 inaccuracy misses: longer line
65 14 blunder loses: left unprotected
65 16 inaccuracy loses: longer line
65 17 mistake misses: longer line
65 18 mistake loses: attacked more often than protected
65 19 blunder misses: attacked more often than protected
65 20 mistake -
65 21 mistake -
65 22 blunder -
65 23 blunder -
65 24 inaccuracy -
65 25 mistake -
65 26 mistake -
65 27 inaccuracy loses: longer line
65 30 blunder -
65 31 mistake -
65 35 mistake misses: longer line
65 37 mistake loses: longer line
65 38 blunder loses: left unprotected
65 40 inaccuracy misses: longer line
65 43 inaccuracy loses: longer line
65 44 inaccuracy misses: longer line
65 45 mistake loses: longer line
65 46 mistake loses: left unprotected
66 23 blunder loses: longer line
66 24 blunder -
66 25 blunder -
66 30 mistake misses: longer line
66 33 mistake loses: longer line
66 34 mistake misses: longer line
66 35 inaccuracy -
66 43 inaccuracy loses: longer line
66 46 blunder misses: longer line
66 50 blunder misses: longer line
66 52 blunder -
67 12 inaccuracy -
67 13 inaccuracy -
67 14 inaccuracy -
67 22 blunder -
67 25 blunder -
67 26 blunder loses: longer line
67 27 blunder misses: longer line
67 30 mistake material, not named
67 31 mistake material, not named
67 38 inaccuracy -
67 44 blunder loses: longer line
67 45 blunder misses: longer line
67 47 inaccuracy misses: longer line
67 50 inaccuracy material, not named
67 59 inaccuracy material, not named
67 63 inaccuracy -
67 64 inaccuracy -
67 69 blunder misses: longer line
67 73 inaccuracy loses: promotion
67 74 blunder loses: longer line
67 76 inaccuracy -
68 6 mistake -
68 9 inaccuracy -
68 11 inaccuracy -
68 23 mistake -
68 24 inaccuracy -
68 26 inaccuracy -
68 29 inaccuracy -
68 30 mistake -
68 31 mistake material, not named
68 36 inaccuracy -
68 38 mistake misses: longer line
68 40 inaccuracy -
68 42 inaccuracy material, not named
68 43 blunder material, not named
68 45 mistake -
68 46 mistake -
68 47 mistake loses: longer line
68 48 mistake -
68 51 inaccuracy -
68 53 mistake -
68 55 inaccuracy material, not named
68 58 mistake -
68 59 mistake -
68 64 inaccuracy misses: longer line
68 67 inaccuracy -
69 2 mistake -
69 36 mistake -
69 37 mistake -
69 39 inaccuracy -
70 19 inaccuracy -
70 22 mistake -
70 23 inaccuracy -
70 30 blunder -
70 31 blunder loses: taken by a cheaper piece
70 36 blunder -
70 37 blunder -
70 38 blunder -
70 39 inaccuracy -
70 40 blunder loses: fork
71 13 inaccuracy -
71 18 inaccuracy -
71 19 inaccuracy -
71 25 mistake loses: longer line
71 29 mistake loses: longer line
71 31 inaccuracy loses: left unprotected
71 46 inaccuracy misses: taken by a cheaper piece
71 48 blunder loses: attacked more often than protected
71 52 mistake -
71 53 mistake -
71 56 mistake material, not named
71 61 mistake material, not named
71 62 blunder loses: longer line
71 63 blunder misses: longer line
71 64 inaccuracy -
71 66 blunder loses: longer line
72 8 blunder loses: left unprotected
72 9 blunder misses: left unprotected
72 19 blunder material, not named
72 25 inaccuracy -
72 27 inaccuracy loses: longer line
72 29 inaccuracy -
72 34 inaccuracy -
72 36 inaccuracy -
72 44 inaccuracy -
72 47 mistake loses: longer line
72 48 mistake loses: longer line
72 49 inaccuracy misses: longer line
72 54 blunder loses: exchanges
72 58 inaccuracy misses: two threats at once
72 78 mistake -
72 80 inaccuracy -
72 85 inaccuracy loses: left unprotected
72 86 mistake misses: left unprotected
73 2 inaccuracy -
73 7 inaccuracy -
73 9 mistake -
73 10 mistake -
73 11 blunder -
73 12 blunder -
73 19 inaccuracy loses: longer line
73 20 mistake misses: longer line
73 24 mistake -
73 25 mistake -
73 26 inaccuracy loses: longer line
73 27 inaccuracy -
73 30 blunder loses: pin
73 33 blunder loses: left unprotected
73 34 blunder misses: left unprotected
73 37 blunder material, not named
73 38 blunder material, not named
73 39 blunder loses: longer line
73 40 blunder misses: longer line
73 42 inaccuracy -
73 44 inaccuracy -
73 45 mistake misses: longer line
73 47 mistake -
73 48 inaccuracy material, not named
73 49 blunder material, not named
73 50 blunder loses: longer line
74 9 inaccuracy -
74 12 inaccuracy -
74 32 mistake loses: longer line
74 37 mistake loses: longer line
74 42 blunder loses: longer line
74 83 inaccuracy misses mate in
75 23 inaccuracy -
75 26 mistake -
75 34 mistake misses: left unprotected
75 41 inaccuracy -
75 46 inaccuracy -
75 47 inaccuracy -
75 58 mistake -
75 60 blunder allows mate in
75 61 blunder misses mate in
75 74 blunder -
76 9 inaccuracy -
76 14 inaccuracy -
76 16 inaccuracy -
76 18 inaccuracy -
76 20 inaccuracy -
76 23 inaccuracy -
76 24 mistake -
76 26 mistake loses: left unprotected
76 28 mistake -
76 49 inaccuracy loses: longer line
77 10 inaccuracy -
77 11 inaccuracy -
77 12 inaccuracy -
77 13 inaccuracy -
77 27 mistake material, not named
77 29 blunder loses: longer line
78 0 inaccuracy -
78 11 blunder loses: exchanges
78 17 mistake loses: longer line
78 18 mistake misses: longer line
78 26 inaccuracy loses: longer line
78 27 mistake misses: longer line
78 32 inaccuracy -
78 36 inaccuracy loses: two threats at once
78 38 inaccuracy -
78 39 mistake -
78 40 mistake -
78 41 blunder -
78 48 blunder loses: longer line
78 49 blunder loses: discovered attack
78 50 blunder misses: discovered attack
78 51 blunder loses: longer line
78 56 blunder loses: longer line
78 57 blunder misses: longer line
78 59 inaccuracy -
78 60 blunder loses: attacked more often than protected
78 63 blunder misses: left unprotected
78 66 mistake -
78 68 inaccuracy -
78 69 inaccuracy -
78 78 blunder -
78 81 inaccuracy -
78 83 mistake loses: longer line
78 88 blunder -
78 93 blunder loses: left unprotected
79 1 mistake loses: left unprotected
79 4 mistake -
79 5 inaccuracy -
79 10 blunder loses: longer line
79 11 mistake misses: longer line
79 13 inaccuracy -
79 16 inaccuracy loses: longer line
79 18 inaccuracy loses: longer line
79 19 inaccuracy misses: longer line
79 23 blunder loses: longer line
79 24 blunder misses: longer line
79 25 mistake -
79 26 inaccuracy -
79 27 inaccuracy -
79 28 inaccuracy -
79 39 mistake misses: longer line
79 40 inaccuracy -
79 41 mistake -
79 44 inaccuracy material, not named
79 47 blunder -
79 50 blunder misses: longer line
79 52 inaccuracy misses: left unprotected
79 54 inaccuracy loses: longer line
79 56 inaccuracy -
79 57 blunder misses: left unprotected
79 58 blunder material, not named
79 59 mistake -
79 60 blunder loses: longer line
79 63 blunder misses: left unprotected
79 64 mistake -
79 65 blunder loses: left unprotected
79 73 blunder loses: attacked more often than protected
80 5 mistake -
80 6 inaccuracy -
80 7 inaccuracy -
80 10 mistake misses: two threats at once
80 11 blunder -
80 12 blunder -
80 13 mistake material, not named
80 14 blunder loses: longer line
80 15 mistake misses: longer line
80 16 inaccuracy loses: longer line
80 17 inaccuracy misses: longer line
80 18 mistake loses: longer line
81 8 inaccuracy -
81 16 mistake -
81 17 inaccuracy -
81 20 mistake -
81 21 mistake -
81 22 mistake -
81 23 inaccuracy -
81 26 mistake -
81 29 mistake -
81 30 mistake -
81 31 mistake -
81 33 mistake -
81 34 blunder -
81 35 mistake -
81 36 mistake loses: longer line
81 41 inaccuracy misses: longer line
81 43 mistake loses: left unprotected
81 48 mistake -
81 49 inaccuracy -
81 50 inaccuracy loses: longer line
81 54 mistake -
81 56 mistake -
81 57 mistake -
81 58 blunder -
81 74 inaccuracy -
81 75 inaccuracy -
81 96 inaccuracy -
81 102 inaccuracy loses: longer line
82 5 inaccuracy -
82 8 inaccuracy material, not named
82 9 inaccuracy -
82 13 mistake loses: longer line
82 14 inaccuracy misses: longer line
82 15 inaccuracy -
82 17 mistake loses: longer line
82 22 inaccuracy -
82 24 blunder -
82 26 inaccuracy -
82 27 blunder loses: longer line
82 29 mistake loses: longer line
82 30 inaccuracy misses: longer line
82 32 blunder loses: longer line
82 34 blunder loses: attacked more often than protected
82 35 blunder misses: attacked more often than protected
82 36 blunder loses: attacked more often than protected
83 5 inaccuracy loses: attacked more often than protected
83 7 inaccuracy -
83 17 inaccuracy -
83 18 inaccuracy -
83 23 blunder loses: two threats at once
83 26 mistake misses: left unprotected
83 27 mistake loses: left unprotected
83 28 mistake misses: left unprotected
83 29 mistake loses: left unprotected
83 30 mistake misses: left unprotected
83 31 mistake -
83 32 mistake -
83 37 inaccuracy loses: longer line
83 44 inaccuracy -
83 49 inaccuracy -
83 50 inaccuracy -
83 51 mistake -
83 53 mistake loses: longer line
83 55 inaccuracy -
83 59 inaccuracy -
84 3 inaccuracy loses: longer line
84 16 inaccuracy -
84 19 inaccuracy material, not named
84 25 inaccuracy loses: longer line
84 26 inaccuracy misses: longer line
84 31 blunder loses: fork
85 2 mistake -
85 3 inaccuracy -
85 4 inaccuracy -
85 6 inaccuracy -
85 9 blunder loses: fork
85 12 blunder misses: taken by a cheaper piece
85 13 blunder material, not named
85 14 blunder material, not named
85 17 inaccuracy misses: longer line
85 24 inaccuracy -
85 33 inaccuracy material, not named
85 34 inaccuracy loses: attacked more often than protected
86 3 inaccuracy -
86 12 inaccuracy -
86 13 inaccuracy -
86 23 inaccuracy -
86 24 inaccuracy -
86 26 mistake -
86 27 mistake -
86 30 blunder loses: longer line
86 32 inaccuracy loses: taken by a cheaper piece
86 36 inaccuracy misses: longer line
86 47 inaccuracy loses: longer line
86 48 mistake misses: longer line
86 53 mistake loses: longer line
86 59 blunder loses: longer line
86 60 blunder misses: longer line
86 61 blunder loses: longer line
86 72 blunder allows mate in
87 22 mistake loses: longer line
87 23 inaccuracy misses: longer line
87 25 inaccuracy misses: longer line
87 31 mistake -
87 51 inaccuracy -
87 52 inaccuracy -
87 55 blunder -
87 57 mistake loses: longer line
87 68 blunder loses: longer line
87 75 blunder loses: left unprotected
88 3 mistake -
88 5 mistake loses: longer line
88 8 mistake -
88 9 inaccuracy -
88 10 mistake -
88 12 blunder loses: left unprotected
88 13 blunder misses: left unprotected
88 17 blunder loses: left unprotected
88 19 inaccuracy loses: left unprotected
89 5 inaccuracy -
89 6 blunder loses: left unprotected
89 8 inaccuracy -
90 20 inaccuracy -
90 34 blunder allows mate in
91 4 inaccuracy -
91 7 inaccuracy -
91 8 mistake loses: longer line
91 9 mistake misses: longer line
91 16 mistake loses: longer line
91 17 inaccuracy misses: longer line
91 18 inaccuracy -
91 21 inaccuracy -
91 22 inaccuracy loses: longer line
91 23 inaccuracy -
91 24 inaccuracy loses: longer line
91 25 mistake -
91 28 inaccuracy misses: longer line
91 32 mistake loses: longer line
91 33 blunder misses: longer line
91 35 inaccuracy -
91 36 mistake -
91 39 mistake -
91 40 mistake loses: longer line
91 41 mistake misses: longer line
91 42 mistake loses: longer line
91 43 blunder loses: left unprotected
91 46 inaccuracy -
91 47 inaccuracy -
91 48 blunder loses: longer line
91 49 blunder loses: longer line
91 76 inaccuracy -
91 77 mistake allows mate in
92 5 inaccuracy -
92 6 inaccuracy -
92 9 inaccuracy loses: longer line
92 10 inaccuracy misses: longer line
92 13 inaccuracy -
92 15 blunder -
92 18 mistake misses: exchanges
92 19 blunder -
92 22 mistake -
92 23 blunder loses: longer line
92 32 blunder loses: left unprotected
92 36 inaccuracy -
92 37 inaccuracy -
92 39 inaccuracy -
92 41 inaccuracy -
92 42 mistake -
92 45 mistake -
92 51 inaccuracy loses: left unprotected
92 55 inaccuracy allows mate in
93 20 inaccuracy -
93 37 inaccuracy loses: longer line
93 38 inaccuracy misses: longer line
93 65 blunder loses: left unprotected
93 66 blunder misses: left unprotected
93 105 blunder -
93 109 inaccuracy -
94 30 inaccuracy -
94 37 inaccuracy -
94 38 inaccuracy -
94 40 mistake -
94 42 blunder loses: left unprotected
94 56 inaccuracy allows mate in
95 11 mistake -
95 14 mistake -
95 15 mistake loses: left unprotected
95 20 inaccuracy -
95 25 inaccuracy -
95 28 mistake misses: longer line
95 29 inaccuracy -
95 30 inaccuracy -
95 33 mistake loses: longer line
95 34 inaccuracy -
95 35 inaccuracy -
95 36 inaccuracy -
95 39 mistake -
95 50 inaccuracy misses: longer line
95 51 inaccuracy loses: longer line
96 1 inaccuracy -
96 8 inaccuracy -
96 13 inaccuracy -
96 21 mistake -
96 22 mistake -
96 23 mistake misses: left unprotected
96 24 inaccuracy misses: longer line
96 27 inaccuracy -
96 30 mistake material, not named
96 31 inaccuracy material, not named
96 33 inaccuracy -
96 34 inaccuracy -
96 36 blunder loses: left unprotected
96 49 blunder allows mate in
96 50 blunder misses mate in
97 4 inaccuracy loses: left unprotected
97 7 inaccuracy loses: longer line
97 8 inaccuracy misses: longer line
97 9 inaccuracy -
97 10 inaccuracy -
97 13 inaccuracy loses: left unprotected
97 14 inaccuracy -
97 15 blunder loses: attacked more often than protected
97 17 mistake -
97 22 blunder -
97 23 blunder -
97 25 inaccuracy misses: longer line
97 38 inaccuracy misses: longer line
97 41 inaccuracy -
97 46 mistake misses: longer line
97 48 blunder loses: left unprotected
98 2 inaccuracy loses: left unprotected
98 3 inaccuracy -
98 14 mistake -
98 16 inaccuracy misses: longer line
98 20 mistake -
98 23 blunder misses: longer line
98 24 mistake loses: longer line
98 26 mistake -
98 35 inaccuracy -
98 40 mistake -
98 41 inaccuracy -
98 47 inaccuracy -
98 52 inaccuracy -
98 54 inaccuracy loses: longer line
99 18 inaccuracy -
99 20 blunder loses: trapped piece
99 59 blunder loses: left unprotected
100 11 inaccuracy -
100 13 inaccuracy misses: longer line
100 20 mistake -
100 25 mistake -
100 26 inaccuracy -
100 28 mistake loses: left unprotected
100 30 blunder material, not named
101 16 mistake -
101 17 mistake -
101 19 inaccuracy -
101 20 inaccuracy -
101 21 inaccuracy -
101 23 blunder -
101 26 blunder loses: attacked more often than protected
101 29 inaccuracy -
101 30 mistake -
101 36 mistake -
101 37 blunder loses: left unprotected
101 39 inaccuracy -
101 67 inaccuracy allows mate in
102 8 inaccuracy -
102 12 blunder -
102 15 blunder -
102 29 blunder loses: pin
102 34 mistake -
102 36 mistake -
102 38 blunder -
102 41 blunder misses: attacked more often than protected
102 42 blunder loses: exchanges
102 43 blunder loses: left unprotected
103 5 inaccuracy -
103 7 inaccuracy -
103 9 inaccuracy -
103 13 inaccuracy -
103 15 mistake material, not named
103 17 inaccuracy -
103 18 mistake -
103 20 blunder misses: left unprotected
103 21 blunder -
103 22 blunder -
103 25 blunder loses: left unprotected
103 27 inaccuracy material, not named
103 28 inaccuracy -
103 29 blunder loses: left unprotected
104 7 inaccuracy -
104 8 inaccuracy -
104 15 inaccuracy loses: longer line
104 16 mistake misses: longer line
104 17 mistake loses: longer line
104 20 blunder misses: left unprotected
104 22 inaccuracy -
104 23 mistake -
104 25 inaccuracy -
104 26 blunder -
104 27 inaccuracy misses: longer line
104 29 mistake misses: exchanges
104 32 mistake -
104 35 inaccuracy loses: longer line
104 38 inaccuracy misses: discovered attack
104 41 inaccuracy -
104 45 mistake -
104 47 inaccuracy loses: taken by a cheaper piece
104 50 mistake -
104 51 mistake -
104 55 mistake -
104 56 mistake loses: longer line
104 57 mistake loses: left unprotected
104 58 mistake misses: left unprotected
104 59 blunder misses: longer line
104 60 inaccuracy -
104 61 mistake loses: longer line
104 77 inaccuracy misses: longer line
105 14 inaccuracy -
105 16 mistake -
105 18 mistake -
105 19 blunder -
105 21 blunder -
105 27 mistake material, not named
105 28 inaccuracy material, not named
105 29 mistake loses: longer line
105 32 inaccuracy misses: longer line
105 38 inaccuracy misses: longer line
105 44 inaccuracy -
105 45 inaccuracy -
105 46 inaccuracy loses: longer line
105 50 inaccuracy -
105 51 blunder loses: attacked more often than protected
105 60 inaccuracy misses: exchanges
105 61 inaccuracy loses: longer line
106 17 mistake loses: left unprotected
106 18 inaccuracy misses: left unprotected
106 22 blunder -
106 27 mistake misses: left unprotected
106 30 mistake -
106 32 inaccuracy -
106 43 inaccuracy loses: longer line
106 44 inaccuracy misses: longer line
106 45 mistake -
106 49 mistake -
106 50 mistake -
106 54 mistake loses: fork
106 55 mistake misses: fork
106 56 inaccuracy -
106 61 blunder allows mate in
106 62 blunder misses mate in
106 64 inaccuracy -
106 65 blunder loses: longer line
106 67 mistake -
106 68 blunder misses: longer line
107 11 inaccuracy -
107 12 mistake -
107 14 inaccuracy -
107 17 inaccuracy loses: longer line
107 45 mistake -
107 46 mistake -
107 47 mistake -
107 48 mistake -
107 53 blunder loses: longer line
107 54 mistake -
107 57 mistake -
107 60 inaccuracy -
107 62 mistake -
107 63 inaccuracy -
107 65 inaccuracy -
107 66 mistake -
107 69 blunder loses: longer line
107 70 mistake misses: longer line
107 72 mistake misses: left unprotected
107 73 mistake misses: longer line
107 74 blunder loses: check wins time
107 79 mistake loses: exchanges
107 81 inaccuracy -
107 85 blunder allows mate in
108 5 mistake material, not named
108 6 blunder material, not named
108 8 mistake -
108 10 inaccuracy loses: left unprotected
108 17 mistake loses: discovered attack
108 18 mistake misses: discovered attack
108 19 inaccuracy material, not named
108 22 inaccuracy -
109 21 inaccuracy -
109 23 blunder -
109 30 blunder -
109 32 blunder loses: taken by a cheaper piece
109 53 blunder allows mate in
110 6 inaccuracy -
110 9 inaccuracy -
110 10 inaccuracy -
110 14 inaccuracy loses: longer line
110 15 inaccuracy misses: longer line
110 16 inaccuracy -
110 21 inaccuracy -
110 35 mistake -
110 36 blunder -
110 37 blunder -
110 39 mistake loses: longer line
110 40 inaccuracy loses: longer line
110 41 inaccuracy loses: longer line
111 6 inaccuracy loses: left unprotected
111 8 inaccuracy -
111 9 inaccuracy -
111 11 blunder loses: left unprotected
111 28 blunder loses: left unprotected
111 31 blunder loses: longer line
111 33 inaccuracy -
111 36 inaccuracy material, not named
111 37 mistake loses: left unprotected
111 41 mistake loses: exchanges
112 6 mistake loses: left unprotected
112 14 inaccuracy loses: left unprotected
112 15 mistake misses: left unprotected
112 22 blunder -
112 23 mistake -
112 25 mistake -
112 27 inaccuracy -
112 30 blunder misses: longer line
112 31 mistake loses: fork
112 37 mistake loses: trapped piece
112 40 inaccuracy material, not named
112 43 blunder loses: left unprotected
112 44 blunder misses: left unprotected
112 45 mistake material, not named
112 47 inaccuracy -
112 48 inaccuracy -
112 50 inaccuracy misses: longer line
112 51 inaccuracy -
112 52 blunder loses: taken by a cheaper piece
112 53 blunder loses: longer line
112 54 blunder loses: taken by a cheaper piece
112 55 blunder loses: longer line
112 56 blunder loses: taken by a cheaper piece
113 2 inaccuracy -
113 4 inaccuracy -
113 6 mistake -
113 7 mistake -
113 9 inaccuracy -
113 11 inaccuracy -
113 12 blunder material, not named
113 13 blunder material, not named
113 14 blunder loses: left unprotected
113 19 inaccuracy -
113 22 blunder loses: fork
113 23 blunder misses: fork
113 24 blunder -
113 25 blunder material, not named
113 26 blunder material, not named
113 29 blunder loses: left unprotected
113 32 blunder loses: left unprotected
114 9 mistake material, not named
114 12 blunder loses: discovered attack
114 16 blunder -
114 18 inaccuracy material, not named
114 21 inaccuracy material, not named
114 26 mistake loses: left unprotected
114 27 blunder loses: left unprotected
114 29 inaccuracy misses: longer line
114 30 blunder loses: left unprotected
114 33 blunder misses: longer line
114 41 blunder -
115 19 inaccuracy misses: longer line
115 26 inaccuracy -
115 33 blunder loses: longer line
115 34 blunder misses: longer line
115 36 inaccuracy -
115 38 inaccuracy loses: left unprotected
115 54 inaccuracy allows mate in
116 0 inaccuracy -
116 6 inaccuracy -
116 8 blunder -
116 9 blunder -
116 10 mistake loses: longer line
116 11 mistake misses: longer line
116 12 mistake -
116 14 inaccuracy material, not named
116 16 mistake loses: exchanges
116 19 inaccuracy misses: longer line
117 13 inaccuracy -
117 24 inaccuracy -
117 26 mistake -
117 30 inaccuracy loses: protector removed
117 31 blunder misses: protector removed
117 34 blunder -
117 35 blunder loses: longer line
117 36 blunder misses: longer line
117 37 inaccuracy -
117 40 blunder material, not named
117 42 inaccuracy allows mate in
118 8 blunder loses: left unprotected
118 9 blunder misses: left unprotected
118 17 inaccuracy -
118 19 inaccuracy -
118 27 inaccuracy misses: longer line
118 31 inaccuracy loses: longer line
118 32 mistake misses: longer line
118 33 blunder -
118 34 mistake -
118 35 inaccuracy -
118 37 mistake loses: protector removed
118 38 blunder misses: protector removed
118 41 mistake -
118 42 blunder -
118 43 inaccuracy -
118 45 blunder loses: exchanges
118 46 blunder misses: exchanges
118 47 blunder loses: longer line
118 48 mistake misses: longer line
118 49 mistake material, not named
119 10 inaccuracy -
119 17 inaccuracy -
119 24 blunder loses: left unprotected
119 30 blunder -
"""

// One candidate of Phase 8 a line: its place in good.json, label, verdict and pattern.

let referenceGoodMoves = """
0 Brilliant label not confirmed|
1 Brilliant avoids losing material|
2 Brilliant wins material|trapped piece
3 Brilliant wins material|longer line
4 Brilliant wins material|longer line
5 Brilliant wins material|fork
6 Brilliant wins material|pin
7 Brilliant label not confirmed|
8 Brilliant nothing proven|
9 Brilliant nothing proven|
10 Brilliant wins material|longer line
11 Brilliant mates|
12 Brilliant avoids losing material|
13 Brilliant label not confirmed|
14 Brilliant wins material|
15 Brilliant wins material|
16 Brilliant nothing proven|
17 Brilliant wins material|trapped piece
18 Brilliant wins material|exchanges
19 Brilliant nothing proven|
20 Brilliant nothing proven|
21 Brilliant wins material|longer line
22 Brilliant wins material|left unprotected
23 Brilliant wins material|discovered attack
24 Brilliant wins material|two threats at once
25 Brilliant nothing proven|
26 Brilliant nothing proven|
27 Brilliant mates|
28 Brilliant nothing proven|
29 Brilliant nothing proven|
30 Brilliant wins material|exchanges
31 Brilliant nothing proven|
32 Brilliant avoids losing material|
33 Brilliant nothing proven|
34 Brilliant label not confirmed|
35 Brilliant mate too long|
36 Brilliant label not confirmed|
37 Brilliant nothing proven|
38 Brilliant nothing proven|
39 Brilliant wins material|trapped piece
40 Brilliant nothing proven|
41 Brilliant avoids losing material|
42 Brilliant nothing proven|
43 Brilliant wins material|longer line
44 Brilliant wins material|longer line
45 Brilliant nothing proven|
46 Brilliant wins material|longer line
47 Brilliant nothing proven|
48 Brilliant wins material|
49 Brilliant wins material|trapped piece
50 Brilliant nothing proven|
51 Brilliant avoids losing material|
52 Brilliant label not confirmed|
53 Brilliant wins material|exchanges
54 Brilliant label not confirmed|
55 Brilliant stops mate|
56 Brilliant nothing proven|
57 Brilliant label not confirmed|
58 Brilliant nothing proven|
59 Brilliant mates|
60 Brilliant wins material|longer line
61 Brilliant nothing proven|
62 Brilliant wins material|promotion
63 Brilliant label not confirmed|
64 Brilliant wins material|attacked more often than protected
65 Brilliant wins material|longer line
66 Brilliant wins material|longer line
67 Brilliant wins material|discovered attack
68 Brilliant nothing proven|
69 Brilliant label not confirmed|
70 Brilliant wins material|taken by a cheaper piece
71 Brilliant label not confirmed|
72 Brilliant nothing proven|
73 Brilliant avoids losing material|
74 Brilliant nothing proven|
75 Brilliant wins material|longer line
76 Brilliant mate too long|
77 Brilliant nothing proven|
78 Strong nothing proven|
79 Strong nothing proven|
80 Strong wins material|two threats at once
81 Strong avoids losing material|
82 Strong avoids losing material|
83 Strong nothing proven|
84 Strong wins material|
85 Strong label not confirmed|
86 Strong nothing proven|
87 Strong wins material|left unprotected
88 Strong wins material|
89 Strong wins material|left unprotected
90 Strong avoids losing material|
91 Strong wins material|
92 Strong nothing proven|
93 Strong avoids losing material|
94 Strong wins material|longer line
95 Strong wins material|left unprotected
96 Strong nothing proven|
97 Strong nothing proven|
98 Strong label not confirmed|
99 Strong wins material|longer line
100 Strong wins material|longer line
101 Strong nothing proven|
102 Strong wins material|longer line
103 Strong nothing proven|
104 Strong wins material|exchanges
105 Strong label not confirmed|
106 Strong nothing proven|
107 Strong wins material|longer line
108 Strong nothing proven|
109 Strong wins material|attacked more often than protected
110 Strong label not confirmed|
111 Strong wins material|left unprotected
112 Strong wins material|longer line
113 Strong wins material|longer line
114 Strong avoids losing material|
115 Strong wins material|left unprotected
116 Strong label not confirmed|
117 Strong avoids losing material|
118 Strong label not confirmed|
119 Strong nothing proven|
120 Strong nothing proven|
121 Strong wins material|longer line
122 Strong nothing proven|
123 Strong avoids losing material|
124 Strong label not confirmed|
125 Strong wins material|longer line
"""
