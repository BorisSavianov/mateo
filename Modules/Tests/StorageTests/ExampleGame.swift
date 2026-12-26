/// The example in section 19 of the data reference.
let exampleGame = #"""
{
  "v": 1,
  "id": "50d858e0985ecc7f60418aaf0cc5ab58",
  "of": null,
  "kind": "computer",
  "begun": "2027-01-05T19:42:10+02:00",
  "start": null,
  "white": {},
  "black": {"engine": "maia3-23m-1", "setting": 1067, "label": 1000, "style": "natural", "opening": null, "pace": "natural"},
  "clock": "600+0",
  "log": "e2e4 e7e5 d1h5 b8c6 h5f7 e8f7 <2 f1c4 g8f6 h5f7 1-0:checkmate",
  "left": [600000, 598700, 595200, 594100, 589400, 591800, null, 587000, 588300, 584500, null],
  "now": [584500, 588300],
  "aids": [],
  "played": [1799171026000, "k7q2m4xa"],
  "notes": {
    "you": ["w", [0, ""]],
    "l:49396985ddc9": [{"m": "g7g6", "from": "916ad30524fb", "n": 1}, [1799171330000, "k7q2m4xa"]],
    "l:30c141d6ad5e": [{"m": "h5f3", "from": "49396985ddc9", "n": 1}, [1799171332000, "k7q2m4xa"]]
  },
  "review": {
    "moves": "03453ca016dc09bb",
    "engine": "stockfish-19",
    "net": "1a298aa575a0",
    "size": [300000, 3000000],
    "maia": "maia3-23m-1",
    "level": [1230, 1067],
    "scores": [[41, 20], [23, 22], [32, 10], [-24, -22], [-23, -85], [-17, -3], ["#1", -266], null],
    "lines": ["e2e4 c7c5 g1f3 b8c6 c2c3 g8f6", "e7e5 g1f3 b8c6 d2d4 e5d4 f3d4", "g1f3 b8c6 f1c4 g8f6 f3g5 d7d5 e4d5 c6b4 e1g1 h7h6 g5f3 e5e4", "d7d6 f1c4 g7g6 h5d1 g8f6 d2d3 f8g7 g1f3 c7c6 e1g1 b7b5 c4b3", "f1c4 g7g6 h5f3 g8f6 g1e2 f8g7", "g7g6 h5f3 g8f6 g1e2 c6a5 d2d3 d7d6 h2h3 a5c4 d3c4 f8g7", "h5f7", null],
    "found": [[680, 680], [623, 623], [53, 612], [448, 97], [789, 789], [72, 678], [778, 778]],
    "key": {"6": [{"s": -27, "l": "g7g6 h5f3 g8f6 g1e2 f8g7 b1c3 e8g8 d2d3 a7a5 a2a3 c6d4 e2d4"}, {"s": -4, "l": "d8e7 b1c3 c6d4 h5d1 c7c6 a2a4 e7g5 e1f1 g5g6 g1f3 d4f3 d1f3"}, {"s": 18, "l": "d8f6 b1c3 f8c5 g1f3 g8e7 d2d3 d7d6 c1e3 c8e6 e3g5 f6g6 h5g6"}]},
    "puzzles": []
  },
  "del": {"on": false, "at": [0, ""], "seen": null}
}
"""#
