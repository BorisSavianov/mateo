// The one move the visitor plays: 16.Qb8+, and then the mate. No drawing here, only what a tap means.
import { moves, positionAfter } from "./game.js";

/** Every legal move of White's in the two positions the visitor moves in. */
const legal = {
  30: `a2a3 c2c3 f2f3 g2g3 h2h3 a2a4 c2c4 f2f4 g2g4 h2h4 g5d2 g5e3 g5f4 g5h4 g5f6 g5h6 g5e7 g5d8
       d1e1 d1f1 d1g1 d1h1 d1d2 d1d3 d1d4 d1d5 d1d6 d1d7 b3a3 b3c3 b3d3 b3e3 b3f3 b3g3 b3h3 b3a4 b3b4
       b3c4 b3b5 b3d5 b3b6 b3e6 b3b7 b3b8 c1b1 c1d2`,
  32: `a2a3 b2b3 c2c3 f2f3 g2g3 h2h3 a2a4 b2b4 c2c4 f2f4 g2g4 h2h4 g5d2 g5e3 g5f4 g5h4 g5f6 g5h6 g5e7
       g5d8 d1e1 d1f1 d1g1 d1h1 d1d2 d1d3 d1d4 d1d5 d1d6 d1d7 d1d8 c1b1 c1d2`,
};

export const LEGAL = Object.fromEntries(
  Object.entries(legal).map(([ply, list]) => {
    const targets = {};
    for (const move of list.trim().split(/\s+/)) (targets[move.slice(0, 2)] ??= []).push(move.slice(2));
    return [ply, targets];
  }),
);

export const start = () => ({ ply: 30, selected: null });

/** What a tap on `square` does: the new state, and what happened. */
export function pick(state, square) {
  const nothing = { state, events: [] };
  const targets = LEGAL[state.ply];
  if (!targets) return nothing;
  const { ply, selected } = state;
  if (positionAfter(ply)[square]?.[0] === "w") {
    if (selected === square) return { state: { ply, selected: null }, events: [{ type: "deselect" }] };
    return { state: { ply, selected: square }, events: [{ type: "select", square, targets: targets[square] ?? [] }] };
  }
  if (!selected) return nothing;
  if (!targets[selected]?.includes(square)) return { state: { ply, selected: null }, events: [{ type: "deselect" }] };
  const solution = moves[ply];
  if (selected !== solution.from || square !== solution.to) {
    return { state: { ply, selected: null }, events: [{ type: "wrong", from: selected, to: square }] };
  }
  return { state: { ply: ply + 1, selected: null }, events: [{ type: "move", ply: ply + 1, from: selected, to: square }] };
}

/** Black's answer to the sacrifice, which is forced. */
export function reply(state) {
  if (state.ply !== 31) return { state, events: [] };
  const { from, to } = moves[31];
  return { state: { ply: 32, selected: null }, events: [{ type: "reply", ply: 32, from, to }] };
}

/** The move that wins from here, if it is the visitor's turn. */
export function hint(state) {
  if (!LEGAL[state.ply]) return null;
  const { from, to } = moves[state.ply];
  return { from, to };
}
