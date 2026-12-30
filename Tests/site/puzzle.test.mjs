import assert from "node:assert/strict";
import { test } from "node:test";
import { chance, evals, moves, notation, positionAfter, score } from "../../site/game.js";
import { hint, LEGAL, pick, reply, start } from "../../site/puzzle.js";

/** Picks square after square and returns what came of the last. */
const play = (...squares) => squares.reduce((result, square) => pick(result.state, square), { state: start(), events: [] });

test("starts on the move before the queen sacrifice", () => {
  assert.deepEqual(start(), { ply: 30, selected: null });
  assert.equal(notation(31), "16. Qb8+!!");
});

test("offers the queen every square she can go to", () => {
  const [event] = play("b3").events;
  assert.equal(event.type, "select");
  assert.deepEqual(
    [...event.targets].sort(),
    ["a3", "a4", "b4", "b5", "b6", "b7", "b8", "c3", "c4", "d3", "d5", "e3", "e6", "f3", "g3", "h3"],
  );
});

test("leaves the position alone after a wrong move", () => {
  const result = play("b3", "b7");
  assert.deepEqual(result.events, [{ type: "wrong", from: "b3", to: "b7" }]);
  assert.deepEqual(result.state, start());
});

test("takes the queen sacrifice", () => {
  const result = play("b3", "b8");
  assert.deepEqual(result.events, [{ type: "move", ply: 31, from: "b3", to: "b8" }]);
  assert.equal(result.state.ply, 31);
});

test("answers with Black's only move, then waits for the mate", () => {
  const forced = reply(play("b3", "b8").state);
  assert.deepEqual(forced.events, [{ type: "reply", ply: 32, from: "d7", to: "b8" }]);
  const mate = pick(pick(forced.state, "d1").state, "d8");
  assert.deepEqual(mate.events, [{ type: "move", ply: 33, from: "d1", to: "d8" }]);
  assert.deepEqual(pick(mate.state, "c1").events, []);
});

test("ignores taps that move nothing", () => {
  assert.deepEqual(play("a5").events, []);
  assert.deepEqual(play("e8").events, []);
  assert.deepEqual(play("b3", "b3").events, [{ type: "deselect" }]);
  assert.deepEqual(play("b3", "a7").events, [{ type: "deselect" }]);
  assert.equal(play("b3", "d1").events[0].type, "select");
});

test("knows the way out", () => {
  assert.deepEqual(hint(start()), { from: "b3", to: "b8" });
  assert.deepEqual(hint({ ply: 32, selected: null }), { from: "d1", to: "d8" });
  assert.equal(hint({ ply: 33, selected: null }), null);
});

test("lists only moves of White's pieces to squares White doesn't hold", () => {
  for (const [ply, count] of [[30, 46], [32, 33]]) {
    const position = positionAfter(ply);
    const all = Object.entries(LEGAL[ply]).flatMap(([from, targets]) => targets.map((to) => [from, to]));
    assert.equal(all.length, count);
    for (const [from, to] of all) {
      assert.equal(position[from]?.[0], "w", `${ply}: ${from}`);
      assert.notEqual(position[to]?.[0], "w", `${ply}: ${from}-${to}`);
    }
  }
});

test("scores every position of the game", () => {
  assert.equal(evals.length, moves.length + 1);
  assert.equal(score(0), "+0.2");
  assert.equal(score(19), "+5.7");
  assert.equal(score(30), "#2");
  assert.equal(score(33), "#");
  assert.ok(chance(0) > 50 && chance(0) < 55);
  assert.equal(chance(33), 100);
});
