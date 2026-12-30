/** Paul Morphy against the Duke of Brunswick and Count Isouard, at the Paris Opera, 1858. */
const score = [
  "e4 e2e4", "e5 e7e5", "Nf3 g1f3", "d6 d7d6", "d4 d2d4", "Bg4 c8g4", "dxe5 d4e5", "Bxf3 g4f3",
  "Qxf3 d1f3", "dxe5 d6e5", "Bc4 f1c4", "Nf6 g8f6", "Qb3 f3b3", "Qe7 d8e7", "Nc3 b1c3", "c6 c7c6",
  "Bg5 c1g5", "b5 b7b5", "Nxb5 c3b5", "cxb5 c6b5", "Bxb5+ c4b5", "Nbd7 b8d7", "O-O-O e1c1 a1d1",
  "Rd8 a8d8", "Rxd7 d1d7", "Rxd7 d8d7", "Rd1 h1d1", "Qe6 e7e6", "Bxd7+ b5d7", "Nxd7 f6d7",
  "Qb8+ b3b8", "Nxb8 d7b8", "Rd8# d1d8",
];

const split = (pair) => ({ from: pair.slice(0, 2), to: pair.slice(2) });

export const moves = score.map((line) => {
  const [san, move, rook] = line.split(" ");
  return { san, ...split(move), ...(rook && { also: split(rook) }) };
});

const start = () => {
  const position = {};
  [..."abcdefgh"].forEach((file, index) => {
    position[file + 1] = "w" + "RNBQKBNR"[index];
    position[file + 2] = "wP";
    position[file + 7] = "bP";
    position[file + 8] = "b" + "RNBQKBNR"[index];
  });
  return position;
};

/** Which piece stands on which square after `ply` half moves. */
export function positionAfter(ply) {
  const position = start();
  for (const move of moves.slice(0, ply)) {
    for (const { from, to } of move.also ? [move, move.also] : [move]) {
      position[to] = position[from];
      delete position[from];
    }
  }
  return position;
}

/** The chess marks the site stamps, by half move. */
export const marks = { 6: "?!", 18: "?", 19: "!", 25: "!", 31: "!!", 33: "#" };

/** The move after `ply` half moves as a score sheet writes it, with its mark. */
export function notation(ply) {
  const move = moves[ply - 1];
  if (!move) return "";
  const mark = marks[ply] && !move.san.endsWith(marks[ply]) ? marks[ply] : "";
  return `${Math.ceil(ply / 2)}${ply % 2 ? "." : "..."} ${move.san}${mark}`;
}
