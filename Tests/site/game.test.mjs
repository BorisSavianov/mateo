import assert from "node:assert/strict";
import { test } from "node:test";
import { moves, positionAfter } from "../../site/game.js";

/** The first field of a FEN string. */
const placement = (position) =>
  [8, 7, 6, 5, 4, 3, 2, 1]
    .map((rank) =>
      [..."abcdefgh"]
        .map((file) => {
          const piece = position[file + rank];
          if (!piece) return " ";
          return piece[0] === "w" ? piece[1] : piece[1].toLowerCase();
        })
        .join("")
        .replace(/ +/g, (gap) => String(gap.length)),
    )
    .join("/");

test("starts from the usual position", () => {
  assert.equal(placement(positionAfter(0)), "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR");
});

test("is the whole game, 33 half moves", () => {
  assert.equal(moves.length, 33);
});

test("castles long, moving the rook with the king", () => {
  const position = positionAfter(23);
  assert.equal(position.c1, "wK");
  assert.equal(position.d1, "wR");
  assert.equal(position.a1, undefined);
});

test("gives up the queen, then mates", () => {
  assert.equal(moves[30].san, "Qb8+");
  assert.equal(moves[32].san, "Rd8#");
  assert.equal(placement(positionAfter(33)), "1n1Rkb1r/p4ppp/4q3/4p1B1/4P3/8/PPP2PPP/2K5");
});

test("every move starts on a piece of the side to move", () => {
  moves.forEach((move, ply) => {
    const piece = positionAfter(ply)[move.from];
    assert.ok(piece, `ply ${ply + 1}: nothing on ${move.from}`);
    assert.equal(piece[0], ply % 2 === 0 ? "w" : "b", `ply ${ply + 1}`);
  });
});
